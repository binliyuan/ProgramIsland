"""Rename private GDScript symbols in a disposable 小芽编程岛 export tree."""
import argparse
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile

# Parse symbol positions only in source code. Course snippets, shader source, node
# paths and comments can all contain syntactically valid GDScript declarations.
WORD = re.compile(r"\b[A-Za-z_]\w*")
LITERAL = re.compile(
    r'''\#[^\r\n]*|(?:\br)?(?P<quote>"{3}|'{3}|(?!"{3}|'{3})["'])'''
    r'''(?:(?!(?P=quote))[^\\]|\\[\s\S])*(?P=quote)|(?P<error>["'])'''
)
DECLARATION = re.compile(r"(?:static[ \t]+)?(func|var|const)\s+(\w+)")
PUBLIC_SIGNATURE = re.compile(r"\b(?:func\s+[A-Za-z]\w*|signal\s+\w+)\s*\(")
PAREN = re.compile(r"[()]")
# Object virtual hooks are not all present in Godot's extension API dump.
HOOKS = {
    "_", "_init", "_static_init", "_notification", "_get", "_set", "_get_property_list",
    "_validate_property", "_property_can_revert", "_property_get_revert", "_to_string",
    "_get_configuration_warnings", "_ready", "_process", "_physics_process", "_input",
    "_enter_tree", "_exit_tree", "_draw", "_gui_input", "_unhandled_input", "_unhandled_key_input",
}


def engine_names():
    """Use the exporting editor's own API, including native virtual callbacks."""
    godot = os.getenv("GODOT") or shutil.which("godot") or "/Applications/Godot.app/Contents/MacOS/Godot"
    with tempfile.TemporaryDirectory() as temp:
        subprocess.run([godot, "--headless", "--dump-extension-api"], check=True, cwd=temp)
        api = json.loads((Path(temp) / "extension_api.json").read_text(encoding="utf-8"))
    names = {item["name"] for item in api["utility_functions"]}
    for cls in api["classes"] + api["builtin_classes"]:
        names.add(cls["name"])
        for group in ("methods", "members", "signals", "properties", "constants"):
            names.update(item["name"] for item in cls.get(group, []))
    return names


def inspect_script(source, candidates, reserved):
    """Collect eligible declarations and mask all non-code at original offsets."""
    def mask(match):
        if match["error"]:
            raise ValueError("Unterminated GDScript literal")
        if match["quote"]:
            reserved.update(WORD.findall(match[0]))
        return re.sub(r"[^\n]", " ", match[0])

    code = LITERAL.sub(mask, source)
    # No dotted properties, dictionary-style keys, signal names, or node paths.
    reserved.update(re.findall(r"(?:\.|@|\b(?:signal|class|class_name|enum)\s+)\s*(\w+)", code))
    reserved.update(re.findall(r"[{,]\s*(\w+)\s*=(?!=)", code))
    for path in re.findall(r"[$%][\w/%]+", code):
        reserved.update(WORD.findall(path))
    # A public argument can have the same spelling as another function's local.
    # Account for constructors used as defaults in multiline signatures.
    for signature in PUBLIC_SIGNATURE.finditer(code):
        depth = 1
        for token in PAREN.finditer(code, signature.end()):
            depth += 1 if token[0] == "(" else -1
            if not depth:
                reserved.update(WORD.findall(code[signature.end():token.start()]))
                break

    function_indent = None
    annotated = False
    for line in code.splitlines():
        body = line.lstrip()
        if not body:
            continue
        indent = len(line) - len(body)
        if function_indent is not None and indent <= function_indent:
            function_indent = None
        if body.startswith("@"):
            # Also handle an annotation and a declaration on the same line.
            found = DECLARATION.search(body)
            if found:
                reserved.add(found[2])
            annotated = not found
            continue
        found = DECLARATION.match(body)
        if found:
            kind, name = found.groups()
            if not annotated and (name.startswith("_") or function_indent is not None):
                candidates.add(name)
            else:
                reserved.add(name)
            if kind == "func":
                function_indent = indent
            annotated = False
    return code


def obfuscate(stage, api_names):
    stage = stage.resolve()
    marker = stage / ".sprout-stage"
    if ((stage / ".git").exists() or stage == Path(__file__).resolve().parents[2]
            or not marker.is_file() or marker.read_bytes() != b"" or not (stage / "project.godot").is_file()):
        raise ValueError("Refusing to rewrite anything except a marked release staging copy")
    scripts = sorted((stage / "scripts").rglob("*.gd"))
    reserved = HOOKS.union(api_names)
    # External scenes, resources and smoke tests must keep their public interfaces.
    for pattern in ("project.godot", "**/*.tscn", "**/*.tres", "tools/**/*.gd"):
        for path in stage.glob(pattern):
            reserved.update(WORD.findall(path.read_text(encoding="utf-8")))

    inspected = {}
    candidates = set()
    used = set()
    for path in scripts:
        if not path.resolve().is_relative_to(stage) or path.is_symlink() or path.stat().st_nlink != 1:
            raise ValueError(f"Unsafe script in staging tree: {path.name}")
        source = path.read_text(encoding="utf-8")
        code = inspect_script(source, candidates, reserved)
        inspected[path] = source, code
        used.update(WORD.findall(code))

    # Use one consistent spelling per project, never a partial scope replacement.
    names = {}
    for symbol in sorted(candidates - reserved):
        while True:
            new = "_v" + secrets.token_hex(6)
            if new not in used and new not in reserved:
                names[symbol] = new
                used.add(new)
                break
    if not names:
        raise ValueError("No eligible GDScript symbols in staging copy")
    count = 0
    for path, (source, code) in inspected.items():
        pieces, end = [], 0
        for token in WORD.finditer(code):
            if token[0] in names:
                pieces.extend((source[end:token.start()], names[token[0]]))
                end = token.end()
        if pieces:
            pieces.append(source[end:])
            path.write_text("".join(pieces), encoding="utf-8")
            count += 1
    return len(names), count


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    symbols, changed = obfuscate(parser.parse_args().stage, engine_names())
    print(f"GDScript: renamed {symbols} internal identifiers in {changed} scripts")
