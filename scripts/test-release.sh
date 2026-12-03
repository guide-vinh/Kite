#!/bin/bash
# Self-test of scripts/release.sh (`make test-dist-scripts`, part of `make test`; no build, no network, no keychain):
# release.sh on a temporary git repo whose dist script is a stub (KITE_RELEASE_DIST) that logs its arguments and
# writes the version and the next build number into project.yml, as the real dist.sh does; for a new release it also
# commits project.yml itself (the real dist.sh tags that commit), so release.sh must not commit again.
# Cases: the suggestion (first release, next patch), Enter accepts it, a bad version re-prompts and ends with
# status 2, a lower version is refused, a dirty tree is refused (docs/design/ may be dirty), answering N publishes
# nothing, the online latest tag (stub KITE_RELEASE_LS_REMOTE), the offline fallback, project.yml behind, y runs dist and commits project.yml only, --dry-run passes through and does not commit; the
# local releases feed (build/dist/feed) next to the legacy clone; the bridge release (KITE_LEGACY_RELEASES_REPO set:
# its tags count, the offline fallback, the confirmation names it; unset: not read).
# Republish (the version equals the latest release): it asks (default No; n and Enter run nothing), y runs dist with
# --republish and commits "(build <n>, republish)", the dry run passes both flags, a build not greater than the local
# feed's is refused, a lower version than the latest release is refused.
# Gate binding (RELCHECK item 2): a real run needs a passing record of HEAD (KITE_GATE_BUILD_DIR in the temp folder),
# or of its parent when the commit since only changes project.yml's version and build lines; no record, a failing
# record, another changed file or another project.yml line stop it before dist; a dry run only warns.
# Feed probe (RELCHECK item 5; stub KITE_RELEASE_PROBE): after a real dist it gets the built app's feed URL and build,
# the previous app's SUPublicEDKey (the new app's when there is none) and dist.conf's legacy feed; a failed probe
# still commits project.yml and ends with status 1; a dry run never probes.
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
export KITE_GATE_BUILD_DIR="$work/gate"
printf '[user]\n\tname = Test\n\temail = test@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"
# Hermetic styling (CLAUDE.md §8): the caller's NO_COLOR and TERM must not decide the color cases. Only the NO_COLOR
# case sets NO_COLOR; pseudo-terminal runs get a color-capable TERM (CI2: the runner has TERM unset or dumb).
unset NO_COLOR
readonly TTY_TERM=xterm-256color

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
# shellcheck disable=SC2329  # invoked through check()
probe_calls_have() { grep -qF -- "$1" "$work/probe-calls" 2> /dev/null; }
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
app_plist() { # <app folder> <build> <key>: the Info.plist values the feed probe reads
    mkdir -p "\$1/Contents" && printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<plist version="1.0"><dict>' \
        '<key>SUFeedURL</key><string>https://example.invalid/latest/appcast.xml</string>' \
        "<key>CFBundleVersion</key><string>\$2</string>" "<key>SUPublicEDKey</key><string>\$3</string>" \
        '</dict></plist>' > "\$1/Contents/Info.plist"
}
app_plist "$root/build/dist/\$2/Kite.app" "\$build" new-key
[ -n "\${STUB_NO_PREVIOUS:-}" ] || app_plist "$root/build/dist/previous/Kite.app" 1 previous-key
python3 -I "$script_dir/build-number.py" write "$root/project.yml" "\$build" || exit 1
python3 -I "$script_dir/dist-tool.py" write-marketing-version "$root/project.yml" "\$2" || exit 1
[ "\${3:-}" = --republish ] && exit 0
git -C "$root" commit --quiet -m "chore(release): Kite \$2 (build \$build)" -- project.yml
EOF
chmod +x "$work/dist-stub"

# The feed probe stub logs its arguments; STUB_PROBE_FAIL makes it fail.
# shellcheck disable=SC2016  # the stub body is single-quoted on purpose
printf '#!/bin/bash\necho "$*" >> "%s/probe-calls"\n[ -z "${STUB_PROBE_FAIL:-}" ]\n' "$work" > "$work/probe-stub"
chmod +x "$work/probe-stub"
probe_calls() { cat "$work/probe-calls" 2> /dev/null; }

# gate_record <ref> [<exit>]: a gate-local.sh record of that commit (passing unless an exit status is given).
gate_record() {
    local sha
    sha=$(git -C "$root" rev-parse "$1") || return 1
    mkdir -p "$KITE_GATE_BUILD_DIR/gate-results"
    printf 'sha: %s\nref: %s\nexit: %s\n' "$sha" "$1" "${2:-0}" > "$KITE_GATE_BUILD_DIR/gate-results/$sha.txt"
}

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
    rm -rf "$KITE_GATE_BUILD_DIR" "$work/probe-calls"
    [ -n "${NO_GATE:-}" ] || gate_record HEAD
}

# feed_in <folder> <version>[/<build>]...: a local appcast in build/dist/<folder> listing these versions (and builds).
feed_in() {
    local entry version build folder="$root/build/dist/$1"
    shift
    mkdir -p "$folder"
    { echo '<rss><channel>'
      for entry in "$@"; do
          version=${entry%%/*} build=""
          [ "$entry" = "$version" ] || build="<sparkle:version>${entry#*/}</sparkle:version>"
          echo "<item>$build<sparkle:shortVersionString>$version</sparkle:shortVersionString></item>"
      done
      echo '</channel></rss>'; } > "$folder/appcast.xml"
}
feed() { feed_in Kite-releases "$@"; } # the legacy clone's feed
main_feed() { feed_in feed "$@"; }    # the feed dist.sh downloaded from the releases repo's latest release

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
    [ -n "${TTY:-}" ] && tty=(env TERM="$TTY_TERM" python3 -I -c "$TTY_RUN")
    printf '%b' "$input" | KITE_DIST_ROOT="$root" KITE_DIST_CONF="${TEST_CONF:-$work/dist.conf}" KITE_RELEASE_DIST="$work/dist-stub" \
        KITE_RELEASE_LS_REMOTE="${LS_STUB:-$work/ls-fail}" KITE_RELEASE_PROBE="$work/probe-stub" \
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
check "release.sh adds no second commit after dist.sh's release commit" test "$(commit_count)" -eq 2
check "the tree is clean after the release" test -z "$(git -C "$root" status --porcelain)"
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
LS_STUB="$work/ls-tags" run '0.1.1\n0.1.0\n0.1.1\n'
expect_status 2 "$status" "a version lower than the latest release is refused"
check "the refusal names the latest release" out_has 'version 0.1.1 is lower than the latest release 0.1.2'
check "a version lower than the latest release runs no dist" no_dist_call

# Republish: the version equals the latest release (0.1.1, published as build 3; project.yml has 0.1.1 build 3).
new_repo 0.1.1 3; feed 0.1.0/2 0.1.1/3
run '0.1.1\nn\n'
expect_status 1 "$status" "republish: n at the republish question stops"
check "republish: the released build is shown" out_has 'v0.1.1 is already released (build 3)'
check "republish: the question is marked and names the new build" \
    out_has '▶ Republish 0.1.1 as build 4, replacing the zip and the feed item? (Enter = No)'
check "republish: the prompt defaults to No" out_has 'Republish v0.1.1 (build 3) as build 4? [y/N]'
check "republish: n runs no dist" no_dist_call
check "republish: n commits nothing" test "$(commit_count)" -eq 1
check "republish: n leaves project.yml" git -C "$root" diff --quiet

new_repo 0.1.1 3; feed 0.1.0/2 0.1.1/3
run '0.1.1\n\n'
expect_status 1 "$status" "republish: Enter at the republish question stops"
check "republish: Enter runs no dist" no_dist_call

new_repo 0.1.1 3; feed 0.1.0/2 0.1.1/3
run '0.1.1\ny\ny\n'
expect_status 0 "$status" "republish: y and y republish"
check "republish: dist runs with --republish" grep -qx 'dist 0.1.1 --republish' "$work/calls"
check "republish: project.yml is committed as build 4, republish" \
    test "$(head_subject)" = 'chore(release): Kite 0.1.1 (build 4, republish)'
check "republish: project.yml has build 4" grep -q 'CURRENT_PROJECT_VERSION: "4"' "$root/project.yml"
check "republish: project.yml keeps 0.1.1" grep -q 'MARKETING_VERSION: "0.1.1"' "$root/project.yml"
check "republish: the final confirmation says republish" out_has '▶ Confirm: y republishes'

new_repo 0.1.1 3; feed 0.1.0/2 0.1.1/3
run '0.1.1\ny\ny\n' --dry-run
expect_status 0 "$status" "republish dry run succeeds"
check "republish dry run passes both flags to dist" grep -qx 'dist 0.1.1 --dry-run --republish' "$work/calls"
check "republish dry run commits nothing" test "$(commit_count)" -eq 1
check "republish dry run leaves project.yml" git -C "$root" diff --quiet

new_repo 0.1.1 2; feed 0.1.0/2 0.1.1/3
run '0.1.1\ny\ny\n'
expect_status 1 "$status" "republish with a build not greater than the feed's is refused"
check "the refusal names both builds" out_has 'build 3 (project.yml + 1) is not greater'
check "a refused republish runs no dist" no_dist_call

new_repo 0.1.2 3
LS_STUB="$work/ls-tags" run '0.1.2\nn\n'
check "republish without a local feed item says dist checks the fetched feed" out_has 'local feeds have no item of 0.1.2'
check "republish without a local item still asks" out_has 'Republish v0.1.2 (build unknown) as build 4? [y/N]'
check "that n runs no dist" no_dist_call

new_repo 0.1.0 2
run '\nyes\n' --dry-run
expect_status 0 "$status" "--dry-run succeeds"
check "--dry-run is passed to dist" grep -qx 'dist 0.1.0 --dry-run' "$work/calls"
check "--dry-run commits nothing" test "$(commit_count)" -eq 1
check "--dry-run leaves project.yml" git -C "$root" diff --quiet
out_has '(dry run)' && pass "the summary says dry run" || fail "the summary says dry run"

# The local feed of the releases repo counts too, and its build wins over the legacy feed's for a republish.
new_repo 0.1.0 2; main_feed 0.2.0
run '\nn\n'
check "the local releases feed suggests its next patch" out_has 'Version [0.2.1]:'
new_repo 0.1.1 4; main_feed 0.1.0/2 0.1.1/5; feed 0.1.0/2 0.1.1/3
run '0.1.1\ny\ny\n'
expect_status 1 "$status" "republish reads the build of the releases feed before the legacy feed"
check "that refusal names build 5" out_has 'released as build 5'

# Bridge release: the legacy repo is set. Its tags count (the releases repo has none yet), the confirmation names it.
printf '%s\n' KITE_TEAM_ID=AAAAAAAAAA KITE_RELEASES_REPO=example-owner/example-app KITE_RELEASES_BRANCH=main \
    KITE_LEGACY_RELEASES_REPO=example-owner/example-releases KITE_LEGACY_RELEASES_BRANCH=main > "$work/bridge.conf"
# shellcheck disable=SC2016  # stub bodies are single-quoted on purpose
printf '#!/bin/bash\ncase "$1" in *example-releases*) printf "a\\trefs/tags/v0.1.6\\n" ;; esac\nexit 0\n' \
    > "$work/ls-legacy"
# shellcheck disable=SC2016  # stub bodies are single-quoted on purpose
printf '#!/bin/bash\ncase "$1" in *example-releases*) exit 128 ;; esac\nexit 0\n' > "$work/ls-legacy-fail"
chmod +x "$work/ls-legacy" "$work/ls-legacy-fail"
new_repo 0.1.6 9
TEST_CONF="$work/bridge.conf" LS_STUB="$work/ls-legacy" run '\ny\n' --dry-run
expect_status 0 "$status" "bridge: the dry run succeeds"
check "bridge: the legacy repo's latest tag counts" \
    out_has 'Latest release (example-owner/example-app, example-owner/example-releases): 0.1.6'
check "bridge: the next patch of the legacy release is suggested" out_has 'Version [0.1.7]:'
check "bridge: the confirmation names the legacy repo" out_has 'Legacy repo:   example-owner/example-releases'
check "bridge: dist runs with the version" grep -qx 'dist 0.1.7 --dry-run' "$work/calls"
new_repo 0.1.6 9; feed 0.1.5 0.1.6
TEST_CONF="$work/bridge.conf" LS_STUB="$work/ls-legacy-fail" run '\nn\n'
check "bridge: an unreachable legacy repo falls back to the local feeds" \
    out_has 'could not reach example-owner/example-app or example-owner/example-releases; using the local copy'
check "bridge: the fallback suggests the next patch" out_has 'Version [0.1.7]:'
new_repo 0.1.6 9
LS_STUB="$work/ls-legacy" run '\nn\n'
check "without the legacy repo only the releases repo is named" out_has 'Latest release (example-owner/example-releases): 0.1.6'
check "without the legacy repo no legacy line is shown" out_lacks 'Legacy repo:'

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
check "steps are numbered" out_has '==> release [1/6] Version'
check "the version prompt is marked with its default" out_has '▶ Enter the new version (Enter = 0.1.0)'
check "the confirmation prompt is marked" out_has '▶ Confirm: y publishes'
check "the feed probe comes after the publish" out_has '==> release [5/6] Feed probe'
check "the last step is the commit" out_has '==> release [6/6] Commit project.yml'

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

# Gate binding (RELCHECK item 2).
NO_GATE=1 new_repo 0.1.0 2
run '\ny\n'
expect_status 1 "$status" "gate: a real run without a gate record stops"
check "gate: without a record no dist runs" no_dist_call
check "gate: the refusal says how to gate HEAD" out_has 'run scripts/gate-local.sh'
check "gate: the refusal says nothing was published" out_has 'HEAD has no passing local gate record; nothing was built or published'

NO_GATE=1 new_repo 0.1.0 2; gate_record HEAD 1
run '\ny\n'
expect_status 1 "$status" "gate: a failing record stops the release"
check "gate: the failing record is named" out_has 'not a passing record (exit: 1)'
check "gate: a failing record runs no dist" no_dist_call

NO_GATE=1 new_repo 0.1.0 2; gate_record HEAD
sed -i '' 's/CURRENT_PROJECT_VERSION: "2"/CURRENT_PROJECT_VERSION: "5"/; s/MARKETING_VERSION: "0.1.0"/MARKETING_VERSION: "0.1.1"/' "$root/project.yml"
git -C "$root" commit --quiet -am "chore(release): Kite 0.1.1 (build 5)"
run '\ny\n'
expect_status 0 "$status" "gate: the parent's record covers a commit of project.yml's version and build only"
check "gate: that release runs dist" grep -qx 'dist 0.1.1' "$work/calls"
check "gate: it says only release bookkeeping changed" out_has 'only release bookkeeping'

NO_GATE=1 new_repo 0.1.0 2; gate_record HEAD
printf '    settings:\n      OTHER: "1"\n' >> "$root/project.yml" && git -C "$root" commit --quiet -am "other setting"
run '\ny\n'
expect_status 1 "$status" "gate: another project.yml change since the record stops"
check "gate: that refusal names project.yml" out_has 'project.yml changed beyond MARKETING_VERSION and CURRENT_PROJECT_VERSION'
check "gate: that refusal runs no dist" no_dist_call

NO_GATE=1 new_repo 0.1.0 2; gate_record HEAD
echo code > "$root/code.swift" && git -C "$root" add code.swift && git -C "$root" commit --quiet -m code
run '\ny\n'
expect_status 1 "$status" "gate: another file changed since the record stops"
check "gate: that refusal names the file" out_has 'code.swift'

NO_GATE=1 new_repo 0.1.0 2
run '\ny\n' --dry-run
expect_status 0 "$status" "gate: a dry run without a record goes on"
check "gate: the dry run warns" out_has 'dry run without a passing gate record'
check "gate: the dry run still runs dist" grep -qx 'dist 0.1.0 --dry-run' "$work/calls"

# Feed probe (RELCHECK item 5).
new_repo 0.1.0 2
run '\ny\n'
check "probe: a real release probes the feed once" test "$(probe_calls | wc -l | tr -d ' ')" -eq 1
check "probe: it gets the built app's feed, the version and build and the previous app's key" \
    test "$(probe_calls)" = '--feed-url https://example.invalid/latest/appcast.xml --version 0.1.0 --build 3 --public-key previous-key'

printf 'KITE_LEGACY_FEED_URL=https://example.invalid/legacy.xml\nKITE_LEGACY_FEED_VERSION=0.1.7\n' | cat "$work/dist.conf" - > "$work/legacy-feed.conf"
new_repo 0.1.0 2
TEST_CONF="$work/legacy-feed.conf" run '\ny\n'
check "probe: dist.conf's legacy feed is probed too" \
    probe_calls_have '--legacy-feed-url https://example.invalid/legacy.xml --legacy-version 0.1.7'

new_repo 0.1.0 2
STUB_NO_PREVIOUS=1 run '\ny\n'
check "probe: without a previous app the new app's key is used" probe_calls_have '--public-key new-key'
check "probe: and that is warned about" out_has 'no previous published app'

new_repo 0.1.0 2
STUB_PROBE_FAIL=1 run '\ny\n'
expect_status 1 "$status" "probe: a failed probe ends with status 1"
check "probe: project.yml is still committed" test "$(head_subject)" = 'chore(release): Kite 0.1.0 (build 3)'
check "probe: the failure says the release is out" out_has 'is published, but the feed probe failed'

new_repo 0.1.0 2
run '\ny\n' --dry-run
check "probe: a dry run never probes" test -z "$(probe_calls)"

new_repo 0.1.0 2
run '' --bogus
expect_status 2 "$status" "an unknown argument is refused"

[ "$failures" -eq 0 ] && { echo "test-release: all passed"; exit 0; }
echo "test-release: $failures failed"
exit 1
