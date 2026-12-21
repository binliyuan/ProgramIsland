"""Verify this game's Godot 4.7.2 Web PCK or Android sparse APK before publishing."""

import argparse
import base64
import hashlib
import io
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile


# File layout: Godot 4.7.2 core/io/file_access_pack.{h,cpp} and file_access_encrypted.cpp.
HEADER = struct.Struct("<4s5IQQ32s32x")
ENTRY = struct.Struct("<QQ16sI")
DIR_ENCRYPTED, REL_FILEBASE, SPARSE = 1, 2, 4
FILE_ENCRYPTED = 1
INDEX = "assets/assets.sparsepck"
ANDROID_FILES = {INDEX, "assets/_cl_", "assets/dexopt/baseline.prof", "assets/dexopt/baseline.profm"}
KEY_VAR = "GODOT_SCRIPT_ENCRYPTION_KEY"

# Never execute code from a build being inspected. Let the engine open each
# encrypted record and verify its integrity. Only the directory needs parsing.
READER = """extends SceneTree
func _initialize() -> void:
    var key := OS.get_environment("GODOT_SCRIPT_ENCRYPTION_KEY").hex_decode()
    var count := OS.get_cmdline_user_args()[0].to_int()
    for i in maxi(1, count):
        var path := str(i) + (".gdc" if FileAccess.file_exists(str(i) + ".gdc") else ".record")
        var f := FileAccess.open_encrypted(path, FileAccess.READ, key)
        if not f:
            quit(1)
            return
        if count == 0:
            print("INDEX ", Marshalls.raw_to_base64(f.get_buffer(f.get_length())))
        elif path.ends_with(".gdc"):
            if f.get_length() < 12 or f.get_buffer(4).get_string_from_ascii() != "GDSC":
                quit(1)
                return
            f.get_32()  # Tokenizer version.
            if f.get_32() == 0:  # Compressed binary tokens have nonzero original length.
                quit(1)
                return
    print("VERIFIED ", count)
    quit()
"""


def check(condition, message):
    if not condition:
        raise ValueError(message)


def read_records(tmp, count):
    godot = os.getenv("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
    result = subprocess.run(
        [godot, "--headless", "--path", str(tmp), "--log-file", str(tmp / "reader.log"),
         "-s", str(tmp / "reader.gd"), "--", str(count)],
        cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
    )
    lines = result.stdout.splitlines()
    check(result.returncode == 0 and f"VERIFIED {count}".encode() in lines,
          "Godot could not validate the encrypted records or compressed scripts")
    if count == 0:
        data = next((line[6:] for line in lines if line.startswith(b"INDEX ")), b"")
        return io.BytesIO(base64.b64decode(data, validate=True))


def wrap_record(path, stream, available, expected=None):
    # PCK omits only the GDEC magic required by FileAccess.open_encrypted.
    header = stream.read(40)
    check(len(header) == 40, "missing encrypted record")
    size, = struct.unpack_from("<Q", header, 16)
    padded = (size + 15) & ~15
    check(40 + padded <= available, "truncated encrypted record")
    if expected is not None:
        check((size, header[:16]) == expected, "record and encrypted index disagree")
    else:
        check(40 + padded == available, "unexpected data after encrypted directory")
    data = stream.read(padded)
    check(len(data) == padded, "truncated encrypted payload")
    path.write_bytes(b"GDEC" + header + data)


def verify_index(tmp, stream, length, apk=None):
    magic, version, major, minor, patch, flags, base, offset, salt = HEADER.unpack(stream.read(HEADER.size))
    check((magic, version, major, minor, patch) == (b"GDPC", 4, 4, 7, 2), "unexpected PCK version")
    check(flags == DIR_ENCRYPTED | REL_FILEBASE | (SPARSE if apk else 0), "unexpected PCK encryption flags")
    if apk:
        check(base == 0 and offset == HEADER.size and 0 not in salt, "invalid sparse PCK header")
    else:
        check(HEADER.size <= base < offset, "invalid file base")
    check(offset + 4 < length, "invalid directory offset")
    stream.seek(offset)
    count, = struct.unpack("<I", stream.read(4))
    check(0 < count < 100000, "invalid file count")
    wrap_record(tmp / "0.record", stream, length - offset - 4)
    directory = read_records(tmp, 0)
    names, assets = set(), set()
    scripts = 0
    for i in range(count):
        path_len, = struct.unpack("<I", directory.read(4))
        check(0 < path_len <= 16384 and path_len % 4 == 0, "invalid entry length")
        name = directory.read(path_len).rstrip(b"\0").decode("utf-8")
        check(name and name not in names and not name.lower().startswith("tools/")
              and not name.lower().endswith((".gd", ".py", ".gdkey")),
              "unexpected source, test tool, or duplicate entry")
        names.add(name)
        rel, size, digest, entry_flags = ENTRY.unpack(directory.read(ENTRY.size))
        check(entry_flags == FILE_ENCRYPTED, f"unencrypted or non-release entry: {name}")
        target = tmp / f"{i}.record"
        if name.endswith(".gdc"):
            target = target.with_suffix(".gdc")
            scripts += 1
        if apk:
            # Godot hashes res:// paths with a salt converted from Latin-1 to UTF-8.
            filename = "assets/" + hashlib.sha256(("res://" + name + salt.decode("latin1")).encode()).hexdigest()
            assets.add(filename)
            with apk.open(filename) as source:
                wrap_record(target, source, apk.getinfo(filename).file_size, (size, digest))
                check(not source.read(1), "unexpected data after sparse record")
        else:
            stream.seek(base + rel)
            wrap_record(target, stream, offset - base - rel, (size, digest))
    check(not directory.read(1), "unexpected trailing entries in index")
    check({"scripts/main.gdc", "project.binary"} <= names, "missing game entry points")
    if apk:
        packed = [n for n in apk.namelist() if n.startswith("assets/") and not n.endswith("/")]
        check(len(packed) == len(set(packed)) and set(packed) - ANDROID_FILES == assets,
              "unexpected or duplicate APK assets")
    read_records(tmp, count)
    return count, scripts


def verify(path):
    key = os.getenv(KEY_VAR, "")
    check(re.fullmatch(r"[0-9a-fA-F]{64}", key) and int(key, 16), f"invalid or missing {KEY_VAR}")
    with tempfile.TemporaryDirectory(prefix="sprout-pack-") as folder:
        tmp = Path(folder)
        (tmp / "reader.gd").write_text(READER, encoding="utf-8")
        if path.suffix.lower() == ".apk":
            with zipfile.ZipFile(path) as apk:
                metadata = apk.read(INDEX)
                return verify_index(tmp, io.BytesIO(metadata), len(metadata), apk)
        check(path.suffix.lower() == ".pck", "expected a .pck or .apk")
        with path.open("rb") as stream:
            return verify_index(tmp, stream, path.stat().st_size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    args = parser.parse_args()
    try:
        count, scripts = verify(args.path)
    except (OSError, ValueError, KeyError, struct.error, subprocess.SubprocessError, zipfile.BadZipFile) as e:
        print(f"Pack verification failed: {e}", file=sys.stderr)
        return 1
    print(f"Verified encrypted directory and {count} encrypted files ({scripts} compressed GDScripts)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
