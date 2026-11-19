#!/bin/bash
# Self-test of scripts/release.sh (`make test-dist-scripts`, part of `make test`; no build, no network, no keychain):
# release.sh on a temporary git repo whose dist script is a stub (KITE_RELEASE_DIST) that logs its arguments and
# writes the version and the next build number into project.yml, as the real dist.sh does after a release.
# Cases: the suggestion (first release, next patch), Enter accepts it, a bad version re-prompts and ends with
# status 2, a lower version is refused, a dirty tree is refused (docs/design/ may be dirty), answering N publishes
# nothing, the online latest tag (stub KITE_RELEASE_LS_REMOTE), the offline fallback, project.yml behind, y runs dist and commits project.yml only, --dry-run passes through and does not commit.
# Output: numbered steps and marked prompts; piped output has no escape codes or bell; on a pseudo-terminal it is
# colored and rings the bell, except with NO_COLOR.
# The temp folder is always removed. Exit status: 0 if every case passes, 1 otherwise.
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
release="$script_dir/release.sh"

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-release: mktemp failed" >&2; exit 1; }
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

# ls-remote stubs: no tags (reachable repo), tags, failure.
printf '#!/bin/bash\nexit 0\n' > "$work/ls-none"
printf '#!/bin/bash\nprintf "a\\trefs/tags/v0.1.0\\nb\\trefs/tags/v0.1.2\\nc\\trefs/tags/junk\\n"\n' > "$work/ls-tags"
printf '#!/bin/bash\necho "fatal: unable to access" >&2\nexit 128\n' > "$work/ls-fail"
chmod +x "$work/ls-none" "$work/ls-tags" "$work/ls-fail"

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

# readonly TTY_RUN: runs argv[1:] with stdout and stderr on a pseudo-terminal and stdin from this process (the piped
# answers), copying everything the terminal shows to stdout; exits with the command's status.
readonly TTY_RUN='import os, pty, subprocess, sys
leader, follower = pty.openpty()
child = subprocess.Popen(sys.argv[1:], stdout=follower, stderr=follower)
os.close(follower)
while True:
    try:
        chunk = os.read(leader, 4096)
    except OSError:
        break
    if not chunk:
        break
    sys.stdout.buffer.write(chunk)
sys.exit(child.wait())'

# run <input> [release.sh arguments...]: output in $work/out, status in $status. TTY=1 runs it on a pseudo-terminal.

run() {
    local input=$1
    shift
    local tty=()
    [ -n "${TTY:-}" ] && tty=(python3 -I -c "$TTY_RUN")
    printf '%b' "$input" | KITE_DIST_ROOT="$root" KITE_DIST_CONF="$work/dist.conf" KITE_RELEASE_DIST="$work/dist-stub" \
        KITE_RELEASE_LS_REMOTE="${LS_STUB:-$work/ls-fail}" \
        ${tty[@]+"${tty[@]}"} "$release" "$@" > "$work/out" 2>&1
    status=$?
}

new_repo 0.1.0 2
LS_STUB="$work/ls-none" run '\nn\n'
out_has 'Version [0.1.0]:' && pass "first release suggests the current version" || fail "first release suggests the current version"
out_has 'Latest release (example-owner/example-releases): none yet' && pass "no release known is reported" || fail "no release known is reported"

new_repo 0.1.0 2; feed 0.0.9 0.1.0
run '\nn\n'
out_has 'Version [0.1.1]:' && pass "next patch is suggested" || fail "next patch is suggested"
out_has 'Latest release (example-owner/example-releases): 0.1.0' && pass "latest released version is shown" || fail "latest released version is shown"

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
LS_STUB="$work/ls-tags" run '\nn\n'
out_has 'Version [0.1.3]:' && pass "online tags 0.1.0, 0.1.2, junk suggest 0.1.3" || fail "online tags suggest 0.1.3"
out_has 'Latest release (example-owner/example-releases): 0.1.2' && pass "the online latest is shown" || fail "the online latest is shown"
out_has 'is behind' && pass "project.yml behind the release is warned about" || fail "project.yml behind warning"

new_repo 0.1.2 2
LS_STUB="$work/ls-tags" run '\nn\n'
out_has 'Version [0.1.3]:' && pass "project.yml equal to the release suggests the next patch" || fail "equal suggests next patch"
out_lacks 'is behind' && pass "no warning when project.yml is up to date" || fail "no warning when up to date"

new_repo 0.1.0 2
LS_STUB="$work/ls-none" run '\nn\n'
out_has 'Version [0.1.0]:' && pass "no online tags suggest project.yml's version" || fail "no tags suggests project.yml"
out_has ': none yet' && pass "no online tags say none yet" || fail "none yet"

new_repo 0.1.0 2; feed 0.1.0
LS_STUB="$work/ls-fail" run '\nn\n'
out_has 'could not reach example-owner/example-releases; using the local copy' && pass "a failed fetch says so" || fail "failed fetch message"
out_has 'Version [0.1.1]:' && pass "a failed fetch falls back to the local appcast" || fail "fallback to appcast"

new_repo 0.1.0 2
LS_STUB="$work/ls-fail" run '\nn\n'
out_has 'none yet' && out_has 'Version [0.1.0]:' && pass "a failed fetch without a local copy suggests project.yml" || fail "failed fetch, no copy"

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

# shellcheck disable=SC2329  # predicates are invoked through check()
out_plain() { ! grep -q $'[\033\a]' "$work/out"; }
# shellcheck disable=SC2329
out_no_escape() { ! grep -q $'\033' "$work/out"; }
# shellcheck disable=SC2329
out_colored() { grep -q $'\033\\[' "$work/out"; }
# shellcheck disable=SC2329
out_rings() { grep -q $'\a' "$work/out"; }

new_repo 0.1.0 2
run '\ny\n'
check "piped output has no escape codes or bell" out_plain
check "steps are numbered" out_has '==> release [1/5] Version'
check "the version prompt is marked with its default" out_has '▶ Enter the new version (Enter = 0.1.0)'
check "the confirmation prompt is marked" out_has '▶ Confirm: y publishes'
check "the last step is the commit" out_has '==> release [5/5] Commit project.yml'

new_repo 0.1.0 2
TTY=1 run '\ny\n'
expect_status 0 "$status" "a run on a terminal succeeds"
check "terminal output is colored" out_colored
check "terminal output rings the bell at a prompt" out_rings
check "the terminal prompt shows the default" out_has 'Version [0.1.0]:'

new_repo 0.1.0 2
NO_COLOR=1 TTY=1 run '\nn\n'
check "NO_COLOR on a terminal has no color" out_no_escape
expect_status 1 "$status" "NO_COLOR keeps the exit status of N"

new_repo 0.1.0 2
run '\ny\n' --dry-run
check "a dry run has four steps" out_has '==> release [4/4] Build, sign and publish'

new_repo 0.1.0 2
run '' --bogus
expect_status 2 "$status" "an unknown argument is refused"

[ "$failures" -eq 0 ] && { echo "test-release: all passed"; exit 0; }
echo "test-release: $failures failed"
exit 1
