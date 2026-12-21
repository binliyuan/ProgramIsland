"""Run with python3 -B tools/release/test_obfuscate.py."""
from pathlib import Path
import re
import tempfile
import unittest

if __package__:
    from .obfuscate import obfuscate
else:
    from obfuscate import obfuscate


class ReleaseSymbols(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / ".sprout-stage").touch()
        (self.root / "project.godot").touch()
        (self.root / "scripts").mkdir()
        self.script = self.root / "scripts" / "main.gd"

    def test_references_and_line_numbers(self):
        source = """var _internal_value = 0
func _helper():
    var subtotal = _internal_value + 1
    return subtotal
func run():
    # _helper and subtotal are not source tokens here
    return _helper()
"""
        self.script.write_text(source)
        child = self.script.with_name("child.gd")
        child.write_text('extends "res://scripts/main.gd"\nfunc more(): return _helper()\n')
        self.assertEqual(obfuscate(self.root, set()), (3, 2))
        output = self.script.read_text()
        field, helper, local = re.findall(r"(?:var|func) (_v[0-9a-f]{12})", output)
        self.assertEqual(len({field, helper, local}), 3)
        self.assertIn(f"var {local} = {field} + 1\n    return {local}", output)
        self.assertIn(f"return {helper}()", child.read_text())
        self.assertIn(f"# _helper and subtotal are not source tokens here\n    return {helper}()", output)
        self.assertEqual(output.count("\n"), source.count("\n"))

    def test_strings_annotations_api_and_dynamic_access(self):
        source = r'''signal completed(reward)
@export var _hero_scene
@export_range(
    1, 100)
var _limit
var _cached
var _dynamic
var _slot
var _other
var _ui
func _notification(what): pass
func _engine_callback(): pass
func _ready(): pass
func _from_scene(): pass
func _from_test(): pass
func _trigger(): pass
func _starter(): pass
func choose(first := Vector2(1, 2),
        second := 3):
    var text = """# script
var _starter
    '_trigger'"""
    var pattern = r"# \d+"
    var escaped = "say \"#\""
    var typed = &'_dynamic'
    var panel = $_ui/_other
    var slots = { _slot = 1 }
    var fields = self._cached
    call('_trigger')
func another():
    var reward = 4
    var second = 2
'''
        (self.root / "tools").mkdir()
        (self.root / "tools" / "test.gd").write_text("game._from_test()\n")
        (self.root / "Main.tscn").write_text('[connection method="_from_scene"]')
        self.script.write_text(source)
        names = {"_engine_callback", "text", "pattern", "escaped", "typed", "panel", "slots"}
        self.assertEqual(obfuscate(self.root, names), (1, 1))
        self.assertEqual(re.sub(r"_v[0-9a-f]{12}", "fields", self.script.read_text()), source)

    def test_rejects_unmarked_project_and_linked_scripts(self):
        marker = self.root / ".sprout-stage"
        marker.unlink()
        self.script.write_text("var _example\n")
        with self.assertRaises(ValueError):
            obfuscate(self.root, set())
        marker.touch()
        self.script.with_name("linked.gd").symlink_to(self.script)
        with self.assertRaises(ValueError):
            obfuscate(self.root, set())
        self.assertEqual(self.script.read_text(), "var _example\n")

    def test_invalid_input_fails_before_any_rewrite(self):
        self.script.write_text("var _example\n")
        for bad in ['"unterminated', '"""unfinished " multiline']:
            self.script.with_name("z.gd").write_text("var _broken = " + bad + "\n")
            with self.assertRaises(ValueError):
                obfuscate(self.root, set())
            self.assertEqual(self.script.read_text(), "var _example\n")


if __name__ == "__main__":
    unittest.main()
