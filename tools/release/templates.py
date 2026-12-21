"""Build private, version-matched Godot export templates for 小芽编程岛."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile

VERSION = "4.7.2"
ARCHIVE_SHA512 = ("15e23f8423003f5d32da07c34a8651e43af23b050cc0dea2d4fba6944ca445d0"
                  "79edb52b66fdf82b6d5739bba1fe707b9e27b8836b19f09f64f313966160f8fc")
ROOT = Path(__file__).resolve().parents[2]
PRIVATE = Path(os.environ.get("SPROUT_PRIVATE_DIR", "~/.config/program-island")).expanduser().resolve()
KEY = PRIVATE / "release.gdkey"
TEMPLATES = {"web": "web_release.zip", "android": "android_release.apk"}
# The project uses GLES3, Chinese text, imported 3D scenes, MP3 and a single-threaded web runtime.
MODULES = ("gdscript text_server_adv freetype svg regex webp jpg mp3 mbedtls godot_physics_2d "
           "godot_physics_3d basis_universal astcenc bcdec etcpak msdfgen").split()


def prepare_private():
    if PRIVATE.is_relative_to(ROOT):
        raise ValueError("Keep keys and templates outside the project")
    PRIVATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    if PRIVATE.stat().st_mode & 0o077:
        raise ValueError(f"Private directory must have permissions 700: {PRIVATE}")


def load_key():
    prepare_private()
    if not KEY.is_file() or KEY.is_symlink() or KEY.stat().st_mode & 0o077:
        raise ValueError(f"Missing or exposed key. Run templates.py init or check permissions (600): {KEY}")
    key = KEY.read_text(encoding="ascii").strip().lower()
    if not re.fullmatch("[0-9a-f]{64}", key) or not int(key, 16):
        raise ValueError("Invalid Godot encryption key")
    return key


def template_dir(key):
    # Keep separate caches for different keys, including during rotation.
    return PRIVATE / VERSION / hashlib.sha256(bytes.fromhex(key)).hexdigest()


def digest(path, algorithm="sha256"):
    result = hashlib.new(algorithm)
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def require_template(platform, key):
    path = template_dir(key) / TEMPLATES[platform]
    checksum = path.with_suffix(".sha256")
    if (not path.is_file() or not checksum.is_file()
            or digest(path) != checksum.read_text().strip()):
        raise ValueError(f"Missing, stale or damaged template. Run templates.py {platform}")
    return path


def android_template(source, base, output):
    # Use the matching official Java launcher and ship only our arm64 release runtime.
    libs = source / "platform/android/java/lib/libs/release/arm64-v8a"
    sdk = Path(os.environ.get("ANDROID_HOME") or os.environ["ANDROID_SDK_ROOT"])
    [strip] = (sdk / "ndk/29.0.14206865/toolchains/llvm/prebuilt").glob("*/bin/llvm-strip")
    names = {"lib/arm64-v8a/libgodot_android.so", "lib/arm64-v8a/libc++_shared.so"}
    with zipfile.ZipFile(base) as original, zipfile.ZipFile(output, "w") as dest:
        for entry in original.infolist():
            name = entry.filename
            if name.startswith("lib/"):
                if name in names:
                    stripped = output.parent / Path(name).name
                    subprocess.run([strip, "--strip-unneeded", "-o", stripped, libs / stripped.name], check=True)
                    dest.write(stripped, name, compress_type=entry.compress_type)
                    names.remove(name)
            else:
                dest.writestr(entry, original.read(entry))
    if names:
        raise ValueError("Not a matching Android template")


def install(source, platform, key, android_base=None):
    folder = template_dir(key)
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    out = folder / TEMPLATES[platform]
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        built = Path(temp) / out.name
        if platform == "android":
            android_template(source, android_base, built)
        else:
            [archive] = (source / "bin").glob("godot.web.template_release.wasm32.nothreads*.zip")
            shutil.copyfile(archive, built)
        with zipfile.ZipFile(built) as files:
            if files.testzip():
                raise ValueError("Corrupt template")
        checksum = built.with_suffix(".sha256")
        checksum.write_text(digest(built) + "\n")
        built.replace(out)
        checksum.replace(out.with_suffix(".sha256"))
    print(f"Installed private template: {out.name}")


def build(platform, key, source, jobs, android_base):
    params = ["platform=" + platform, "threads=no" if platform == "web" else "arch=arm64",
              "target=template_release", "optimize=size", "lto=none", "debug_symbols=no",
              "scu_build=yes", "scu_limit=8", "vulkan=no", "modules_enabled_by_default=no"]
    params.extend(f"module_{name}_enabled=yes" for name in MODULES)
    env = dict(os.environ, SCRIPT_AES256_ENCRYPTION_KEY=key)
    subprocess.run(["scons", f"-j{jobs}", *params], cwd=source, env=env, check=True)
    install(source, platform, key, android_base)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["init", "web", "android", "all"])
    parser.add_argument("--source", type=Path, help="Official godot-4.7.2-stable.tar.xz")
    parser.add_argument("--jobs", type=int, default=6)
    parser.add_argument("--android-base", type=Path, default=Path.home() /
                        f"Library/Application Support/Godot/export_templates/{VERSION}.stable/android_release.apk")
    args = parser.parse_args()
    os.umask(0o077)
    prepare_private()
    if args.action == "init":
        with KEY.open("x", encoding="ascii") as dest:
            dest.write(secrets.token_hex(32) + "\n")
        print(f"Created {KEY}. Back it up privately.")
        return
    key = load_key()
    if args.action != "web" and not args.android_base.is_file():
        parser.error("Supply the matching official android_release.apk with --android-base")
    if not args.source or digest(args.source, "sha512") != ARCHIVE_SHA512:
        parser.error("Provide the official Godot 4.7.2 source release archive via --source")
    # SCons generates key-bearing C++ and caches. Never build in a tracked source tree.
    for platform in TEMPLATES if args.action == "all" else [args.action]:
        with tempfile.TemporaryDirectory(dir=PRIVATE) as tmp:
            with tarfile.open(args.source, "r:xz") as archive:
                archive.extractall(tmp)  # Pinned upstream SHA-512 checked above.
            build(platform, key, Path(tmp) / f"godot-{VERSION}-stable", args.jobs, args.android_base)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        sys.exit(str(exc))
