"""Fail unless every remote package Xcode checked out matches the committed lockfiles exactly.

Usage: python3 -I scripts/verify-pins.py <workspace-state.json> <Package.resolved> [<Package.resolved> ...]
       python3 -I scripts/verify-pins.py --names-unlocked <workspace-state.json> <Package.resolved> [...]

Xcode does not write a committed project-level Package.resolved for this project (the generated .xcodeproj is
ignored), so the lock is enforced here instead: same set of remote packages, same revision for each (and the same
version where a lockfile names one). The lockfile is scripts/app-package-pins.resolved (Sparkle, the app target's own
package, DECISIONS N1); no kit has a remote dependency (TE-MIG-05). `make verify-pins` copies the app lockfile into the
generated project before resolving, so Xcode writes the workspace pins there. A package locked twice must have the
same revision in both.
"""

import json
import sys


def resolved_pins(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    return {
        pin["identity"]: (pin["state"]["revision"], pin["state"].get("version"))
        for pin in data["pins"]
    }


def checked_out_pins(path):
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    pins = {}
    for dependency in data["object"]["dependencies"]:
        ref = dependency["packageRef"]
        if ref["kind"] != "remoteSourceControl":
            continue
        checkout = dependency["state"]["checkoutState"]
        pins[ref["identity"]] = (checkout["revision"], checkout.get("version"))
    return pins


def merged_lock(paths):
    """The pins of every lockfile; a package with two different locks is a problem."""
    expected, problems = {}, []
    for path in paths:
        for identity, pin in resolved_pins(path).items():
            if identity in expected and expected[identity] != pin:
                problems.append(f"  {identity}: locked differently in {path}: {pin} vs {expected[identity]}")
            expected[identity] = pin
    return expected, problems


def mismatch(want, got):
    if want is None or got is None:
        return want != got
    want_revision, want_version = want
    got_revision, got_version = got
    return want_revision != got_revision or (want_version is not None and want_version != got_version)


def names_unlocked(state, lockfiles):
    """Exit 0 when `state` names a checked-out package no lockfile has (a package since removed, whose entry Xcode
    keeps), else 1. `make resolve-pins` then lets Xcode write the state again."""
    try:
        actual = checked_out_pins(state)
    except FileNotFoundError:
        sys.exit(1)
    expected, _ = merged_lock(lockfiles)
    sys.exit(0 if set(actual) - set(expected) else 1)


def main():
    if len(sys.argv) >= 4 and sys.argv[1] == "--names-unlocked":
        names_unlocked(sys.argv[2], sys.argv[3:])
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    expected, problems = merged_lock(sys.argv[2:])
    actual = checked_out_pins(sys.argv[1])
    for identity in sorted(set(expected) | set(actual)):
        want, got = expected.get(identity), actual.get(identity)
        if mismatch(want, got):
            problems.append(f"  {identity}: lockfile={want} checked-out={got}")
    if problems:
        sys.exit("Package pins do not match the lockfiles:\n" + "\n".join(problems))
    print(f"verify-pins: {len(actual)} remote package(s) match the lockfiles")


if __name__ == "__main__":
    main()
