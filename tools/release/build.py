"""Obfuscate, test, encrypt and verify a disposable release build."""
import argparse
import configparser
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from concurrent.futures import ThreadPoolExecutor

import obfuscate
import templates

ROOT = templates.ROOT
HERE = Path(__file__).resolve().parent
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
SIGN_ENV = ["GODOT_ANDROID_KEYSTORE_RELEASE_" + suffix for suffix in ("PATH", "USER", "PASSWORD")]
PRESETS = {"android": "Android", "web": "Web"}


def configure(source, dest, paths):
    # Load the same settings as the editor, but enforce the release policy only in staging.
    config = configparser.ConfigParser(interpolation=None)
    config.optionxform = str
    config.read_string(source.read_text(encoding="utf-8"))
    found = set()
    for section in config.sections():
        if not re.fullmatch(r"preset\.\d+", section):
            continue
        preset = config[section]
        platform = json.loads(preset["platform"]).lower()
        if platform not in paths:
            continue
        if platform in found or json.loads(preset["name"]) != PRESETS[platform]:
            raise ValueError("Unexpected or duplicate export preset")
        found.add(platform)
        preset.update(encryption_include_filters='"*"', encryption_exclude_filters='""',
                      encrypt_pck="true", encrypt_directory="true", script_export_mode="2")
        options = config[section + ".options"]
        expected = "res://.godot/protected/" + templates.TEMPLATES[platform]
        if json.loads(options.get("custom_template/release", '""')) != expected:
            raise ValueError("Restore the protected release template path in export_presets.cfg")
        options["custom_template/release"] = json.dumps(str(paths[platform]), ensure_ascii=False)
        if platform == "android":
            options["package/signed"] = "true"
            if options.get("gradle_build/use_gradle_build") != "false":
                raise ValueError("Protected Android template requires direct APK export")
        elif options.get("variant/thread_support") != "false" or options.get("variant/extensions_support") != "false":
            raise ValueError("Protected Web template requires single-thread mode without extensions")
    if found != set(paths):
        raise ValueError("Missing export preset")
    with dest.open("w", encoding="utf-8") as out:
        config.write(out, space_around_delimiters=False)


def stage_project(stage, paths):
    stage.mkdir()
    (stage / ".sprout-stage").touch()
    # Never copy editor state, credentials, personal saves or previous exports.
    for name in ("project.godot", "Main.tscn"):
        shutil.copyfile(ROOT / name, stage / name)
    for folder in ("scripts", "scenes", "assets"):
        shutil.copytree(ROOT / folder, stage / folder,
                        ignore=shutil.ignore_patterns(".*", "*.gdkey", "*.keystore", "*.jks", "*.apk"))
    (stage / "tools").mkdir()
    for script in (ROOT / "tools").glob("*.gd"):
        shutil.copyfile(script, stage / "tools" / script.name)
    configure(ROOT / "export_presets.cfg", stage / "export_presets.cfg", paths)
    count, changed = obfuscate.obfuscate(stage, obfuscate.engine_names())
    print(f"Renamed {count} internal identifiers in {changed} scripts", flush=True)


def run_godot(stage, *args, extra=None, label="godot"):
    env = {k: v for k, v in os.environ.items() if k not in SIGN_ENV}
    if extra:
        env.update(extra)
    log = stage.parent / (label + ".log")
    result = subprocess.run([GODOT, "--headless", "--path", str(stage), "--log-file", str(log), *args],
                            env=env, cwd=stage, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, timeout=1800)
    output = result.stdout
    if result.returncode or "SCRIPT ERROR:" in output or "ERROR:" in output:
        if extra:
            for value in extra.values():
                if value:
                    output = output.replace(value, "[private]")
        errors = [line for line in output.splitlines() if "ERROR:" in line or "FAIL " in line]
        raise RuntimeError("\n".join(errors[:12] or output.splitlines()[-12:]) or "Godot failed")
    if "-s" in args:
        if "失败 0" not in output:
            raise RuntimeError("Missing successful test result: " + args[args.index("-s") + 1])
        print(output.strip().splitlines()[-1], flush=True)


def signing(test):
    if test:
        store = Path.home() / ".android/debug.keystore"
        if not store.is_file():
            raise ValueError("Missing local Android debug keystore")
        return dict(zip(SIGN_ENV, [str(store), "androiddebugkey", "android"]))
    if not all(os.environ.get(name) for name in SIGN_ENV):
        raise ValueError("Supply all three GODOT_ANDROID_KEYSTORE_RELEASE_* variables or use --test-sign")
    return {name: os.environ[name] for name in SIGN_ENV}


def check_runtime(template, dest):
    # Reject an exporter that silently fell back to an engine built without our key.
    with zipfile.ZipFile(template) as expected:
        if dest.suffix == ".apk":
            with zipfile.ZipFile(dest) as apk:
                runtime = "lib/arm64-v8a/libgodot_android.so"
                matches = apk.read(runtime) == expected.read(runtime)
        else:
            matches = dest.with_suffix(".wasm").read_bytes() == expected.read("godot.wasm")
        if not matches:
            raise ValueError("Exported runtime does not match the protected template")


def export(stage, out, platform, key, credentials, test, template):
    verify_env = dict(os.environ, GODOT=GODOT, GODOT_SCRIPT_ENCRYPTION_KEY=key)
    for name in SIGN_ENV:
        verify_env.pop(name, None)
    extra = {"GODOT_SCRIPT_ENCRYPTION_KEY": key}
    if platform == "android":
        extra.update(credentials)
        dest = out / ("sprout-test.apk" if test else "sprout.apk")
        pack = dest
    else:
        dest = out / "web/index.html"
        dest.parent.mkdir()
        pack = dest.with_suffix(".pck")
    print(f"Exporting {platform}", flush=True)
    run_godot(stage, "--export-release", PRESETS[platform], str(dest), extra=extra)
    check_runtime(template, dest)
    subprocess.run([sys.executable, str(HERE / "verify_pack.py"), str(pack)], check=True, env=verify_env)
    if platform == "web":
        # This tutorial opens in a separate browser tab, outside the PCK.
        shutil.copyfile(stage / "assets/tutorials/crystal-collection.mp4", dest.parent / "crystal-collection.mp4")
        if not all(dest.with_suffix(ext).is_file() for ext in (".html", ".js", ".wasm")):
            raise ValueError("Incomplete Web export")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=["web", "android", "all"])
    parser.add_argument("--out", type=Path, help="New output directory (default: timestamped directory in dist/)")
    parser.add_argument("--test-sign", action="store_true", help="Use local Android debug certificate for testing")
    parser.add_argument("--full", action="store_true", help="Replay all 920 levels in each language before export")
    args = parser.parse_args()
    platforms = list(PRESETS) if args.platform == "all" else [args.platform]
    name = args.platform + datetime.now().strftime("-%Y%m%d-%H%M%S")
    dest = (args.out or ROOT / "dist" / name).resolve()
    if dest.is_relative_to(ROOT) and not dest.is_relative_to(ROOT / "dist"):
        parser.error("Use dist/ or an output directory outside the project")
    if dest.exists():
        parser.error(f"Choose a new --out directory. Already exists: {dest}")
    os.umask(0o077)
    key = templates.load_key()
    paths = {name: templates.require_template(name, key) for name in platforms}
    credentials = signing(args.test_sign) if "android" in platforms else {}
    version = subprocess.check_output([GODOT, "--version"], text=True)
    if not version.startswith(templates.VERSION + ".stable."):
        parser.error(f"Expected Godot {templates.VERSION} stable")
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.is_relative_to(ROOT / "dist"):
        (ROOT / "dist/.gdignore").touch()
    with tempfile.TemporaryDirectory(prefix="sprout-stage-") as tmp, \
            tempfile.TemporaryDirectory(dir=dest.parent, prefix=".sprout-build-") as pending:
        stage = Path(tmp) / "project"
        out = Path(pending) / "output"
        out.mkdir()
        stage_project(stage, paths)
        run_godot(stage, "--import")
        run_godot(stage, "-s", "tools/verify_campaign.gd")
        if "android" in platforms:
            run_godot(stage, "--fixed-fps", "60", "-s", "tools/smoke_android_layout.gd", label="android-ui")
        def replay(course):
            run_godot(stage, "--fixed-fps", "60", "-s", "tools/smoke_campaign.gd",
                      "--", "--mode", course, *(["--all"] if args.full else []), label=course)

        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(replay, ("blocks", "python", "cpp")))
        for platform in platforms:
            export(stage, out, platform, key, credentials, args.test_sign, paths[platform])
        out.rename(dest)
    print(f"Verified output: {dest}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, configparser.Error, subprocess.SubprocessError, zipfile.BadZipFile) as exc:
        sys.exit(str(exc))
