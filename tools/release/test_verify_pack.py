"""Run with Godot 4.7.2. Set SPROUT_TEST_APK=1 to also exercise the Android exporter."""

import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile


VERIFY = Path(__file__).with_name("verify_pack.py").resolve()
GODOT = os.getenv("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
KEY_VAR = "GODOT_SCRIPT_ENCRYPTION_KEY"
PRESET = """[preset.0]
name="{platform}"
platform="{platform}"
export_filter="all_resources"
include_filter=""
exclude_filter="{exclude}"
encryption_include_filters="*"
encryption_exclude_filters="{unencrypted}"
encrypt_pck=true
encrypt_directory=true
script_export_mode={mode}
[preset.0.options]
package/unique_name="org.example.sproutprobe"
package/signed=false
architectures/arm64-v8a=true
"""


class TestPack(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.project = self.root / "fixture"
        (self.project / "scripts").mkdir(parents=True)
        (self.project / "tools").mkdir()
        (self.project / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="SproutProbe"\n'
            'config/features=PackedStringArray("4.7")\n[rendering]\n'
            'renderer/rendering_method="gl_compatibility"\n'
            'textures/vram_compression/import_etc2_astc=true\n'
        )
        (self.project / "scripts/main.gd").write_text('extends Node\nfunc _ready():\n\tpass\n')
        (self.project / "tools/probe.gd").write_text('extends Node\n')
        self.key = secrets.token_hex(32)

    def export(self, platform="Web", exclude="tools/*", unencrypted="", mode=2):
        (self.project / "export_presets.cfg").write_text(PRESET.format(
            platform=platform, exclude=exclude, unencrypted=unencrypted, mode=mode))
        apk = platform == "Android"
        path = self.root / ("test.apk" if apk else "index.pck")
        result = subprocess.run(
            [GODOT, "--headless", "--log-file", str(self.root / "export.log"),
             "--export-release" if apk else "--export-pack", platform, str(path)],
            cwd=self.project, env={**os.environ, KEY_VAR: self.key},
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120,
        )
        self.assertEqual(result.returncode, 0, "Godot fixture export failed")
        return path

    def verify(self, path, expected, key=None):
        env = {**os.environ, KEY_VAR: self.key if key is None else key}
        proc = subprocess.run([sys.executable, str(VERIFY), str(path)], cwd=self.root, env=env,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60)
        if self.key in proc.stdout or (key and key in proc.stdout):
            self.fail("verifier logged an encryption key")
        self.assertEqual(proc.returncode, 0 if expected is None else 1, proc.stdout)
        self.assertIn(expected or "1 compressed GDScripts", proc.stdout)

    def test_valid_pack_requires_correct_key(self):
        path = self.export()
        self.verify(path, None)
        for key in ("", "0" * 64, "q" * 64):
            self.verify(path, "invalid or missing", key)
        self.verify(path, "could not validate", secrets.token_hex(32))

    def test_broken_directory_or_resource_is_rejected(self):
        path = self.export()
        data = path.read_bytes()
        base = int.from_bytes(data[24:32], "little")
        directory = int.from_bytes(data[32:40], "little")
        for index, message in [(20, "encryption flags"), (directory + 44, "could not validate"),
                               (base + 40, "could not validate")]:
            changed = bytearray(data)
            changed[index] ^= 1
            path.write_bytes(changed)
            self.verify(path, message)

    def test_unprotected_script_or_accidental_tools_are_rejected(self):
        self.verify(self.export(unencrypted="*.gdc"), "unencrypted")
        self.verify(self.export(mode=0), "unexpected source")
        self.verify(self.export(exclude=""), "test tool")

    @unittest.skipUnless(os.getenv("SPROUT_TEST_APK") == "1", "requires Android export template and SDK")
    def test_sparse_bundle_and_loose_source(self):
        path = self.export("Android")
        self.verify(path, None)
        with zipfile.ZipFile(path, "a") as apk:
            apk.writestr("assets/scripts/main.gd", "extends Node")
        self.verify(path, "unexpected or duplicate APK assets")


if __name__ == "__main__":
    unittest.main()
