"""Fail unless every remote package Xcode checked out matches the committed lockfile exactly.

Usage: python3 -I scripts/verify-pins.py <workspace-state.json> <Package.resolved>

Xcode does not write a project-level Package.resolved for this project (all remote
dependencies are transitive through local packages), so the lock is enforced here instead:
same set of remote packages, same revision for each.
"""

import json
import sys


def resolved_pins(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    return {pin["identity"]: pin["state"]["revision"] for pin in data["pins"]}


def checked_out_pins(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    pins = {}
    for dependency in data["object"]["dependencies"]:
        ref = dependency["packageRef"]
        if ref["kind"] != "remoteSourceControl":
            continue
        pins[ref["identity"]] = dependency["state"]["checkoutState"]["revision"]
    return pins


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    expected = resolved_pins(sys.argv[2])
    actual = checked_out_pins(sys.argv[1])
    problems = []
    for identity in sorted(set(expected) | set(actual)):
        want, got = expected.get(identity), actual.get(identity)
        if want != got:
            problems.append(f"  {identity}: lockfile={want} checked-out={got}")
    if problems:
        sys.exit("Package pins do not match the lockfile:\n" + "\n".join(problems))
    print(f"verify-pins: {len(actual)} remote package(s) match the lockfile")


if __name__ == "__main__":
    main()
