#!/bin/bash
# Last steps of `make release-build`, after the Release build and its warning and recorder gates passed: copies the built app
# to the release folder with ditto (keeps the signature; an older copy there is replaced), runs
# `codesign --verify --deep --strict --verbose=2` on that copy, and checks its Info.plist against the expected bundle
# id, version and build number. Prints the app path, bundle id, version and build number read back from the copy.
# Exit status: 0 on success, 1 on any failure (the caller then leaves project.yml unchanged).
#
# Usage: scripts/finish-release.sh <built App.app> <release folder> <expected bundle id> <expected version> <expected build number>
set -u

if [ $# -ne 5 ]; then
    echo "usage: $0 <built App.app> <release folder> <expected bundle id> <expected version> <expected build number>" >&2
    exit 2
fi
built_app=$1
release_dir=$2
expected_id=$3
expected_version=$4
expected_build=$5

fail() { echo "release-build: $1" >&2; exit 1; }

[ -d "$built_app/Contents/MacOS" ] || fail "no built app at $built_app"
mkdir -p "$release_dir" || fail "cannot create $release_dir"
release_app="$release_dir/$(basename "$built_app")"
rm -rf "$release_app" || fail "cannot remove the older $release_app"
ditto "$built_app" "$release_app" || fail "copy to $release_app failed"

echo "release-build: codesign --verify --deep --strict --verbose=2 $release_app"
codesign --verify --deep --strict --verbose=2 "$release_app" || fail "codesign --verify failed for $release_app"

plist="$release_app/Contents/Info.plist"
read_key() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null; }
bundle_id=$(read_key CFBundleIdentifier) || fail "no CFBundleIdentifier in $plist"
version=$(read_key CFBundleShortVersionString) || fail "no CFBundleShortVersionString in $plist"
build=$(read_key CFBundleVersion) || fail "no CFBundleVersion in $plist"
[ "$bundle_id" = "$expected_id" ] || fail "bundle id is $bundle_id, expected $expected_id"
[ "$version" = "$expected_version" ] || fail "version is $version, expected $expected_version"
[ "$build" = "$expected_build" ] || fail "build number is $build, expected $expected_build"

echo "release-build: app       $release_app"
echo "release-build: bundle id $bundle_id"
echo "release-build: version   $version (build $build)"
