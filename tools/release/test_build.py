"""Guard the shipping settings, isolated key cache and target runtimes."""
import configparser
import os
from pathlib import Path
import secrets
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import build
import templates


class BuildTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)

    def test_release_policy_on_both_presets(self):
        config = self.root / "export_presets.cfg"
        paths = {k: self.root / v for k, v in templates.TEMPLATES.items()}
        build.configure(build.ROOT / config.name, config, paths)
        result = configparser.ConfigParser(interpolation=None)
        result.read(config, encoding="utf-8")
        for idx, name in enumerate(("android", "web")):
            section = result[f"preset.{idx}"]
            self.assertEqual(section["platform"], f'"{build.PRESETS[name]}"')
            self.assertEqual(section["encrypt_pck"], "true")
            self.assertEqual(section["encrypt_directory"], "true")
            self.assertEqual(section["encryption_include_filters"], '"*"')
            self.assertEqual(section["encryption_exclude_filters"], '""')
            self.assertEqual(section["script_export_mode"], "2")
            self.assertIn("tools/*", section["exclude_filter"])
            self.assertNotIn("script_encryption_key", section)
            self.assertEqual(result[f"preset.{idx}.options"]["custom_template/release"], f'"{paths[name]}"')
        self.assertEqual(result["preset.0.options"]["package/signed"], "true")

    def test_unknown_key_or_damaged_template_stops_build(self):
        key_path = self.root / "release.gdkey"
        with patch.multiple(templates, PRIVATE=self.root, KEY=key_path):
            with self.assertRaises(ValueError):
                templates.load_key()
            key_path.write_text("0" * 64)
            key_path.chmod(0o600)
            with self.assertRaises(ValueError):
                templates.load_key()
            key_path.write_text(secrets.token_hex(32))
            key = templates.load_key()
            key_path.chmod(0o644)
            with self.assertRaises(ValueError):
                templates.load_key()
            folder = templates.template_dir(key)
            folder.mkdir(parents=True)
            web = folder / "web_release.zip"
            web.write_bytes(b"test")
            web.with_suffix(".sha256").write_text(templates.digest(web))
            self.assertEqual(templates.require_template("web", key), web)
            with self.assertRaises(ValueError):
                templates.require_template("web", secrets.token_hex(32))
            web.write_bytes(b"unexpected")
            with self.assertRaises(ValueError):
                templates.require_template("web", key)

    def test_mismatched_runtime_is_rejected(self):
        for platform, file in (("web", "godot.wasm"), ("android", "lib/arm64-v8a/libgodot_android.so")):
            template = self.root / templates.TEMPLATES[platform]
            with zipfile.ZipFile(template, "w") as archive:
                archive.writestr(file, b"custom")
            output = self.root / ("index.html" if platform == "web" else "game.apk")
            for content in (b"custom", b"other"):
                if platform == "web":
                    output.with_suffix(".wasm").write_bytes(content)
                else:
                    with zipfile.ZipFile(output, "w") as archive:
                        archive.writestr(file, content)
                if content == b"custom":
                    build.check_runtime(template, output)
                else:
                    with self.assertRaises(ValueError):
                        build.check_runtime(template, output)

    def test_no_implicit_test_certificate(self):
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaises(ValueError):
                build.signing(False)


if __name__ == "__main__":
    unittest.main()
