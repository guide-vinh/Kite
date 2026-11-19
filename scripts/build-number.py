"""Read and bump the app's build number (CURRENT_PROJECT_VERSION) in project.yml.

`make release-build` (a local build) uses `current`, the build number of the last release; only a release
(scripts/dist.sh dist, run by `make release`) uses `next` and then `write`, so every published build is newer than any
local build and Sparkle offers it (DECISIONS 2026-11-19).

Usage:
  python3 -I scripts/build-number.py current <project.yml>    prints the number
  python3 -I scripts/build-number.py next <project.yml>       prints the number + 1 (file unchanged)
  python3 -I scripts/build-number.py write <project.yml> <n>  writes n, only if n is the number + 1

The file must hold exactly one `CURRENT_PROJECT_VERSION:` line whose value is a positive integer (quoted or not);
anything else is refused with exit status 1 and the file is left unchanged. `write` changes that one line only (the
value, keeping its indentation and quoting) and leaves every other byte of the file as it was.
"""

import os
import re
import sys
import tempfile

LINE = re.compile(r'^(?P<head>\s*CURRENT_PROJECT_VERSION:\s*)(?P<quote>"?)(?P<value>[^"\s#]*)(?P=quote)(?P<tail>\s*)$')
KEY = re.compile(r"^\s*CURRENT_PROJECT_VERSION:")


class BuildNumberError(Exception):
    pass


def read_lines(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read().splitlines(keepends=True)


def locate(lines):
    """Returns (index, match, number) of the single CURRENT_PROJECT_VERSION line."""
    indices = [i for i, line in enumerate(lines) if KEY.match(line)]
    if not indices:
        raise BuildNumberError("no CURRENT_PROJECT_VERSION line")
    if len(indices) > 1:
        raise BuildNumberError(f"{len(indices)} CURRENT_PROJECT_VERSION lines, expected one")
    index = indices[0]
    match = LINE.match(lines[index].rstrip("\r\n"))
    value = match.group("value") if match else ""
    if not value.isdigit() or not value.isascii() or int(value) < 1:
        raise BuildNumberError(f"CURRENT_PROJECT_VERSION is not a positive integer: {value or '(empty)'}")
    return index, match, int(value)


def write(path, lines, index, match, number):
    ending = lines[index][len(lines[index].rstrip("\r\n")):]
    quote = match.group("quote")
    lines[index] = f"{match.group('head')}{quote}{number}{quote}{match.group('tail')}{ending}"
    folder = os.path.dirname(os.path.abspath(path))
    handle = tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="", dir=folder, delete=False)
    with handle:
        handle.write("".join(lines))
    os.chmod(handle.name, os.stat(path).st_mode & 0o7777)
    os.replace(handle.name, path)


def main(argv):
    if len(argv) < 3 or argv[1] not in ("current", "next", "write") or (argv[1] == "write") != (len(argv) == 4):
        print(__doc__.strip(), file=sys.stderr)
        return 2
    command, path = argv[1], argv[2]
    try:
        lines = read_lines(path)
        index, match, number = locate(lines)
        if command == "current":
            print(number)
        elif command == "next":
            print(number + 1)
        else:
            wanted = argv[3]
            if not wanted.isdigit() or not wanted.isascii() or int(wanted) != number + 1:
                raise BuildNumberError(f"refusing to write {wanted}: the next build number is {number + 1}")
            write(path, lines, index, match, int(wanted))
    except (OSError, UnicodeDecodeError, BuildNumberError) as error:
        print(f"build-number: {path}: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
