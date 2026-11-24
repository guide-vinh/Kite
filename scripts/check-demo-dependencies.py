#!/usr/bin/env python3
"""TEMB second guard: the `TerminalEmbedDemo` target in project.yml depends on the TerminalUI package product only.

Usage: check-demo-dependencies.py [project.yml]   (default: the repo's project.yml)
Exit status: 0 when the target exists and its only dependency is `package: TerminalKit, product: TerminalUI`,
and its sources stay under Demo/; 1 otherwise (each problem printed).

project.yml is read as text (no YAML library in the repo's toolchain): the target block is the lines indented under
`  TerminalEmbedDemo:` inside `targets:`, its dependencies the `- ` items under its `dependencies:` key.
"""
import pathlib
import sys

TARGET = "TerminalEmbedDemo"
ALLOWED = [{"package": "TerminalKit", "product": "TerminalUI"}]
SOURCES_ROOT = "Demo/"


def indent(line):
    return len(line) - len(line.lstrip(" "))


def target_block(lines):
    """The lines of the demo target (below its name), or None."""
    in_targets = False
    for number, line in enumerate(lines):
        if line.strip() == "" or line.lstrip().startswith("#"):
            continue
        if indent(line) == 0:
            in_targets = line.rstrip() == "targets:"
            continue
        if in_targets and indent(line) == 2 and line.strip() == TARGET + ":":
            block = []
            for inner in lines[number + 1:]:
                if inner.strip() and not inner.lstrip().startswith("#") and indent(inner) <= 2:
                    break
                block.append(inner)
            return block
    return None


def list_items(block, key):
    """The `- ` items under `key:` (indent 4) as dicts of their `name: value` pairs."""
    items, inside = [], False
    for line in block:
        text = line.split(" #", 1)[0].rstrip()
        if not text.strip() or text.lstrip().startswith("#"):
            continue
        if indent(text) == 4:
            inside = text.strip() == key + ":"
            continue
        if not inside:
            continue
        body = text.strip()
        if body.startswith("- "):
            items.append({})
            body = body[2:].strip()
        if items and ":" in body:
            name, value = body.split(":", 1)
            items[-1][name.strip()] = value.strip().strip("\"'")
        elif items and body:
            items[-1]["path"] = body
    return items


def main():
    default = pathlib.Path(__file__).resolve().parent.parent / "project.yml"
    path = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else default
    block = target_block(path.read_text(encoding="utf-8").splitlines())
    if block is None:
        print(f"check-demo-dependencies: no target {TARGET} in {path}")
        return 1
    problems = []
    dependencies = list_items(block, "dependencies")
    if dependencies != ALLOWED:
        problems.append(f"{TARGET} dependencies are {dependencies}, expected only {ALLOWED}")
    sources = list_items(block, "sources")
    if not sources:
        problems.append(f"{TARGET} lists no sources")
    for source in sources:
        if not source.get("path", "").startswith(SOURCES_ROOT):
            problems.append(f"{TARGET} source {source} is outside {SOURCES_ROOT}")
    for problem in problems:
        print("check-demo-dependencies: " + problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
