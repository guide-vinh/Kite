#!/bin/bash
# Self-test of scripts/publish.sh (`make test-dist-scripts`, part of `make test`; no build, no network, no keychain):
# publish.sh on a temporary git repo whose dist script is a stub (KITE_PUBLISH_DIST) that logs its arguments and
# writes the version and the next build number into project.yml, as the real dist.sh does after a release.
# Cases: the suggestion (first release, next patch), Enter accepts it, a bad version re-prompts and ends with
# status 2, a lower version is refused, a dirty tree is refused (docs/design/ may be dirty), answering N publishes
# nothing, y runs dist and commits project.yml only, --dry-run passes through and does not commit.
# The temp folder is always removed. Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
publish="$script_dir/publish.sh"

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-publish: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT
root="$work/root"
export GIT_CONFIG_GLOBAL="$work/gitconfig" GIT_CONFIG_NOSYSTEM=1
printf '[user]\n\tname = Test\n\temail = test@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"

failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1${2:+ ($2)}"; failures=$((failures + 1)); }
check() { # <name> <condition command...>
    local name=$1
    shift
    if "$@"; then pass "$name"; else fail "$name"; fi
}
expect_status() { # <expected> <actual> <name>
    if [ "$2" -eq "$1" ]; then pass "$3"; else fail "$3" "exit $2, expected $1"; fi
}
out_has() { grep -qF -- "$1" "$work/out"; }
out_lacks() { ! out_has "$1"; }
dist_calls() { cat "$work/calls" 2> /dev/null; }
no_dist_call() { [ ! -s "$work/calls" ]; }
head_subject() { git -C "$root" log -1 --format=%s; }
commit_count() { git -C "$root" rev-list --count HEAD; }

cat > "$work/dist.conf" <<'EOF'
KITE_TEAM_ID=AAAAAAAAAA
KITE_RELEASES_REPO=example-owner/example-releases
KITE_RELEASES_BRANCH=main
EOF

cat > "$work/dist-stub" <<EOF
#!/bin/bash
echo "\$*" >> "$work/calls"
[ "\${1:-}" = dist ] || exit 2
[ "\${3:-}" = --dry-run ] && exit 0
build=\$(python3 -I "$script_dir/build-number.py" next "$root/project.yml") || exit 1
python3 -I "$script_dir/build-number.py" write "$root/project.yml" "\$build" || exit 1
python3 -I "$script_dir/dist-tool.py" write-marketing-version "$root/project.yml" "\$2" || exit 1
EOF
chmod +x "$work/dist-stub"

# new_repo <marketing version> <build>: a fresh repo with one commit; no appcast clone.
new_repo() {
    rm -rf "$root" "$work/calls"
    mkdir -p "$root/docs/design"
    printf 'name: Kite\ntargets:\n  Kite:\n    settings:\n      base:\n        MARKETING_VERSION: "%s"\n        CURRENT_PROJECT_VERSION: "%s"\n' \
        "$1" "$2" > "$root/project.yml"
    echo design > "$root/docs/design/a.pen"
    echo build/ > "$root/.gitignore"
    git -C "$root" init --quiet && git -C "$root" add project.yml docs .gitignore && git -C "$root" commit --quiet -m init
}

# feed <version>...: a local clone of the releases repo whose appcast lists these versions.
feed() {
    local version
    mkdir -p "$root/build/dist/Kite-releases"
    { echo '<rss><channel>'
      for version in "$@"; do echo "<item><sparkle:shortVersionString>$version</sparkle:shortVersionString></item>"; done
      echo '</channel></rss>'; } > "$root/build/dist/Kite-releases/appcast.xml"
}

# run <input> [publish.sh arguments...]: output in $work/out, status in $status.
run() {
    local input=$1
    shift
    printf '%b' "$input" | KITE_DIST_ROOT="$root" KITE_DIST_CONF="$work/dist.conf" KITE_PUBLISH_DIST="$work/dist-stub" \
        "$publish" "$@" > "$work/out" 2>&1
    status=$?
}

new_repo 0.1.0 2
run '\nn\n'
out_has 'Version [0.1.0]:' && pass "first release suggests the current version" || fail "first release suggests the current version"
out_has 'Latest released version: none' && pass "no release known is reported" || fail "no release known is reported"

new_repo 0.1.0 2; feed 0.0.9 0.1.0
run '\nn\n'
out_has 'Version [0.1.1]:' && pass "next patch is suggested" || fail "next patch is suggested"
out_has 'Latest released version: 0.1.0' && pass "latest released version is shown" || fail "latest released version is shown"

new_repo 0.1.0 2; feed 0.1.9 0.1.10
run '\nn\n'
out_has 'Version [0.1.11]:' && pass "versions compare numerically" || fail "versions compare numerically"

new_repo 0.1.0 2; feed 0.1.0
run '\ny\n'
expect_status 0 "$status" "Enter accepts the suggestion and y publishes"
check "dist ran with the suggested version" grep -qx 'dist 0.1.1' "$work/calls"
check "project.yml was committed" test "$(head_subject)" = 'chore(release): Kite 0.1.1 (build 3)'
out_has 'releases/tag/v0.1.1' && pass "the release URL is printed" || fail "the release URL is printed"
out_has 'git push' && pass "the push reminder is printed" || fail "the push reminder is printed"
check "only project.yml is in the commit" test "$(git -C "$root" show --name-only --format= HEAD)" = project.yml

new_repo 0.1.0 2
run 'abc\n1.2\n01.0.0\n'
expect_status 2 "$status" "three bad versions end with status 2"
check "a bad version asks again" test "$(grep -c 'Version \[' "$work/out")" -eq 3
check "bad versions run no dist" no_dist_call

new_repo 0.2.0 2
run '0.1.0\n0.1.5\n0.0.1\n'
expect_status 2 "$status" "a lower version is refused"
check "a lower version runs no dist" no_dist_call

new_repo 0.1.0 2
run 'abc\n0.3.0\ny\n'
expect_status 0 "$status" "a good version after a bad one is accepted"
check "the typed version reaches dist" grep -qx 'dist 0.3.0' "$work/calls"

new_repo 0.1.0 2
echo change >> "$root/project.yml"
run '\ny\n'
expect_status 1 "$status" "a dirty tree is refused"
check "a dirty tree runs no dist" no_dist_call
out_has 'project.yml' && pass "the dirty path is listed" || fail "the dirty path is listed"

new_repo 0.1.0 2
echo untracked > "$root/notes.txt"
run '\ny\n'
expect_status 1 "$status" "an untracked file outside docs/design is refused"

new_repo 0.1.0 2
echo more >> "$root/docs/design/a.pen"
echo new > "$root/docs/design/b.pen"
run '\ny\n'
expect_status 0 "$status" "changes under docs/design are allowed"
check "design changes are not committed" test "$(git -C "$root" status --porcelain | wc -l | tr -d ' ')" -eq 2

new_repo 0.1.0 2
run '\nn\n'
expect_status 1 "$status" "answering N stops"
check "N runs no dist" no_dist_call
check "N commits nothing" test "$(commit_count)" -eq 1
new_repo 0.1.0 2
run '\n'
expect_status 1 "$status" "end of input at the confirmation stops"
check "end of input runs no dist" no_dist_call

new_repo 0.1.0 2
run '\nyes\n' --dry-run
expect_status 0 "$status" "--dry-run succeeds"
check "--dry-run is passed to dist" grep -qx 'dist 0.1.0 --dry-run' "$work/calls"
check "--dry-run commits nothing" test "$(commit_count)" -eq 1
check "--dry-run leaves project.yml" git -C "$root" diff --quiet
out_has '(dry run)' && pass "the summary says dry run" || fail "the summary says dry run"

new_repo 0.1.0 2
run '' --bogus
expect_status 2 "$status" "an unknown argument is refused"

[ "$failures" -eq 0 ] && { echo "test-publish: all passed"; exit 0; }
echo "test-publish: $failures failed"
exit 1
