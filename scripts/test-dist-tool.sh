#!/bin/bash
# Self-test of scripts/dist-tool.py (`make test-dist-scripts`, part of `make test`; pure, temporary files only):
#   - versions: x.y.z validation and ordering, reading and writing project.yml's MARKETING_VERSION;
#   - the appcast: a new empty feed, a feed with items, XML escaping of the version and URL, the item lands before
#     </channel>, the same version twice and a lower build refused, the dry-run marker, argument checks;
#   - a republish: --replace swaps the item of the latest version in place (other items byte for byte), refuses a
#     missing or older version and a build not greater than the feed's; feed-build and republish-check;
#   - feed-latest: the item of the highest build (not the last one), its five fields; ties, no numeric build, a
#     missing signature and a feed that is not RSS are refused;
#   - feed-signature (SECFIX 2): the signature and signed bytes of a feed sign_update signed (warning comment and
#     block at the end); no block, two blocks, text after it, a wrong length and a missing field are refused;
#     appcast-add starting from a signed feed drops the old warning and signature;
#   - same-repo: GitHub https, scp-style and ssh:// forms of one repo match (case, .git and a trailing slash
#     ignored); another owner, repo or host is refused; other URLs match only verbatim.
# The temp folder (under $TMPDIR) is always removed. Exit status: 0 if every case passes, 1 otherwise.

# shellcheck disable=SC2329  # the predicates below are invoked indirectly, through check()
set -u

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dist_tool=(python3 -I "$script_dir/dist-tool.py")

work=$(cd "$(mktemp -d)" && pwd -P) || { echo "test-dist-tool: mktemp failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT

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
out_has() { grep -q -- "$1" "$work/out"; }
file_has() { grep -qF -- "$2" "$1"; }

tool() { # <expected status> <name> <dist-tool arguments...>
    local expected=$1 name=$2 status
    shift 2
    "${dist_tool[@]}" "$@" > "$work/out" 2>&1
    status=$?
    expect_status "$expected" "$status" "$name"
}

# py <code> <args...>: a Python check (python3 -I) that exits 0 when it holds.
py() { python3 -I -c "$1" "${@:2}"; }
readonly ITEMS='import sys, xml.etree.ElementTree as E
N = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
items = E.parse(sys.argv[1]).getroot().find("channel").findall("item")
print(" ".join(i.findtext(N + "shortVersionString") + "/" + i.findtext(N + "version") for i in items))'
items_are() { [ "$(py "$ITEMS" "$1")" = "$2" ]; }
readonly BEFORE_CHANNEL='import sys
text = open(sys.argv[1]).read()
tail = text[text.rindex("</item>") + len("</item>"):text.rindex("</channel>")]
sys.exit(0 if tail.strip() == "" and text.count("</channel>") == 1 else 1)'
last_item_before_channel() { py "$BEFORE_CHANNEL" "$1"; }

project_yml() { # <file> <version> <build>
    cat > "$1" <<EOF
name: Kite
targets:
  Kite:
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.example.kite-test
        MARKETING_VERSION: "$2"
        CURRENT_PROJECT_VERSION: "$3"
EOF
}

test_versions() {
    tool 0 "1.0.0 is greater than 0.1.0" check-version 1.0.0 0.1.0
    tool 0 "0.10.0 is greater than 0.9.0 (numeric, not text)" check-version 0.10.0 0.9.0
    tool 0 "the same version is accepted" check-version 0.1.0 0.1.0
    tool 1 "a lower version is refused" check-version 0.0.9 0.1.0
    tool 1 "x.y is refused" check-version 1.0 0.1.0
    tool 1 "a leading zero is refused" check-version 01.0.0 0.1.0
    tool 1 "a pre-release suffix is refused" check-version 1.0.0-beta 0.1.0
    tool 1 "an empty version is refused" check-version "" 0.1.0
    tool 2 "check-version with one argument is refused" check-version 1.0.0
    project_yml "$work/project.yml" 0.1.0 2
    tool 0 "marketing-version reads project.yml" marketing-version "$work/project.yml"
    check "it prints 0.1.0" test "$(cat "$work/out")" = 0.1.0
    cp "$work/project.yml" "$work/project-before.yml"
    tool 0 "write-marketing-version writes a greater version" write-marketing-version "$work/project.yml" 1.0.0
    check "only that line changed" sh -c "diff '$work/project-before.yml' '$work/project.yml' | grep -c '^[<>]' | grep -qx 2"
    check "the new line keeps its quotes" file_has "$work/project.yml" '        MARKETING_VERSION: "1.0.0"'
    cp "$work/project.yml" "$work/project-same.yml"
    tool 0 "write-marketing-version with the same version succeeds" write-marketing-version "$work/project.yml" 1.0.0
    check "and leaves the file untouched" cmp -s "$work/project-same.yml" "$work/project.yml"
    tool 1 "write-marketing-version refuses a lower version" write-marketing-version "$work/project.yml" 0.2.0
    tool 1 "write-marketing-version refuses a bad version" write-marketing-version "$work/project.yml" 2.0
    printf '        MARKETING_VERSION: "3.0.0"\n' >> "$work/project.yml"
    tool 1 "two MARKETING_VERSION lines are refused" marketing-version "$work/project.yml"
    tool 2 "an unknown command is refused" frobnicate
}

# add <expected> <name> <version> <build> <out> [extra arguments...]: appcast-add with fixed test values.
add() {
    local expected=$1 name=$2 version=$3 build=$4 out=$5
    shift 5
    tool "$expected" "$name" appcast-add --out "$work/$out" --item-out "$work/$out.item" --title Kite \
        --link https://example.invalid/appcast.xml --version "$version" --build "$build" \
        --url "https://example.invalid/v$version/Kite.zip" --length 1234 --min-system 14.0 \
        --pub-date "Wed, 11 Nov 2026 00:00:00 GMT" "$@"
}

test_appcast() {
    add 0 "an item goes into a new, empty feed" 1.0.0 3 one.xml --signature c2lnLW9uZQ==
    check "the new feed has that one item" items_are "$work/one.xml" "1.0.0/3"
    check "the item is the last thing before </channel>" last_item_before_channel "$work/one.xml"
    check "the item carries the signature" file_has "$work/one.xml" 'sparkle:edSignature="c2lnLW9uZQ=="'
    check "the item carries the minimum system" file_has "$work/one.xml" '<sparkle:minimumSystemVersion>14.0<'
    check "the item file holds the item alone" sh -c "grep -c '<item>' '$work/one.xml.item' | grep -qx 1"
    add 0 "a missing --feed file starts a new feed" 1.0.0 3 missing.xml --signature c2ln --feed "$work/none.xml"
    add 0 "an item goes into a feed with items" 1.1.0 4 two.xml --signature c2lnLXR3bw== --feed "$work/one.xml"
    check "both items are there, the new one last" items_are "$work/two.xml" "1.0.0/3 1.1.0/4"
    check "the new item is the last thing before </channel>" last_item_before_channel "$work/two.xml"
    check "the older item is unchanged" file_has "$work/two.xml" 'sparkle:edSignature="c2lnLW9uZQ=="'
    add 1 "the same version twice is refused" 1.1.0 5 three.xml --signature c2ln --feed "$work/two.xml"
    check "nothing is written after a refusal" test ! -e "$work/three.xml"
    add 1 "a build not greater than the feed's is refused" 1.2.0 4 three.xml --signature c2ln --feed "$work/two.xml"
    add 0 "a version and URL with XML characters are escaped" '1.0.0<&">' 3 escaped.xml --signature 'a"b<c&'
    check "the escaped feed parses back to the same values" py 'import sys, xml.etree.ElementTree as E
N = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
item = E.parse(sys.argv[1]).getroot().find("channel").find("item")
url = item.find("enclosure").get("url")
sig = item.find("enclosure").get(N + "edSignature")
ok = item.findtext(N + "shortVersionString") == "1.0.0<&\">" and url.endswith("v1.0.0<&\">/Kite.zip")
sys.exit(0 if ok and sig == "a\"b<c&" else 1)' "$work/escaped.xml"
    add 0 "--unsigned writes a dry-run item" 1.0.0 3 unsigned.xml --unsigned
    check "the signature is marked as not signed" file_has "$work/unsigned.xml" 'sparkle:edSignature="NOT-SIGNED-DRY-RUN"'
    check "a comment says never to publish it" file_has "$work/unsigned.xml" "DRY RUN: not signed"
    test_appcast_refusals
}

test_appcast_refusals() {
    add 2 "--signature and --unsigned together are refused" 1.0.0 3 bad.xml --signature c2ln --unsigned
    add 2 "no signature option is refused" 1.0.0 3 bad.xml
    add 2 "an empty signature is refused" 1.0.0 3 bad.xml --signature ""
    tool 2 "appcast-add without --version is refused" appcast-add --out "$work/bad.xml" --item-out "$work/bad.item"
    add 1 "a non-numeric build is refused" 1.0.0 three bad.xml --signature c2ln
    echo "not a feed" > "$work/garbage.xml"
    add 1 "a feed that is not XML is refused" 1.0.0 3 bad.xml --signature c2ln --feed "$work/garbage.xml"
    printf '<rss version="2.0"><channel></channel><channel></channel></rss>\n' > "$work/channels.xml"
    add 1 "a feed with two channels is refused" 1.0.0 3 bad.xml --signature c2ln --feed "$work/channels.xml"
    check "no output after the refusals" test ! -e "$work/bad.xml"
    tool 0 "appcast-new writes an empty feed" appcast-new --out "$work/new.xml" --title Kite --link https://example.invalid/a
    check "the empty feed parses with no item" items_are "$work/new.xml" ""
    tool 1 "appcast-new refuses an existing file" appcast-new --out "$work/new.xml" --title Kite --link https://e.invalid
}

changed_lines_are_item_fields() { # <before> <after>: every changed line is the date, build or signature
    ! diff "$1" "$2" | grep '^[<>]' | grep -vqE 'pubDate|sparkle:version>|edSignature'
}

test_replace() {
    add 0 "a feed with 1.0.0 and 1.1.0 for the republish" 1.1.0 4 rep.xml --signature b2xk --feed "$work/one.xml"
    add 0 "--replace swaps the item of the latest version" 1.1.0 5 rep2.xml --signature bmV3 --feed "$work/rep.xml" \
        --replace --pub-date "Thu, 19 Nov 2026 00:00:00 GMT"
    check "the feed has one 1.1.0 item, now build 5, in place" items_are "$work/rep2.xml" "1.0.0/3 1.1.0/5"
    check "the new item has the new signature" file_has "$work/rep2.xml" 'sparkle:edSignature="bmV3"'
    check "the old signature is gone" sh -c "! grep -q 'b2xk' '$work/rep2.xml'"
    check "the new item has the new date" file_has "$work/rep2.xml" "Thu, 19 Nov 2026"
    check "the other item is kept" file_has "$work/rep2.xml" 'sparkle:edSignature="c2lnLW9uZQ=="'
    check "the item is still the last thing before </channel>" last_item_before_channel "$work/rep2.xml"
    check "--replace changes only the date, build and signature lines" \
        changed_lines_are_item_fields "$work/rep.xml" "$work/rep2.xml"
    add 1 "--replace with a build equal to the feed's is refused" 1.1.0 4 rep3.xml --signature c2ln \
        --feed "$work/rep.xml" --replace
    add 1 "--replace with a lower build is refused" 1.1.0 3 rep3.xml --signature c2ln --feed "$work/rep.xml" --replace
    add 1 "--replace of an older version is refused" 1.0.0 9 rep3.xml --signature c2ln --feed "$work/rep.xml" --replace
    add 1 "--replace of a version not in the feed is refused" 1.2.0 9 rep3.xml --signature c2ln \
        --feed "$work/rep.xml" --replace
    add 1 "--replace without a feed is refused" 1.1.0 9 rep3.xml --signature c2ln --replace
    check "nothing is written after the --replace refusals" test ! -e "$work/rep3.xml"
    tool 0 "feed-build reads the build of a version" feed-build "$work/rep.xml" 1.1.0
    check "it prints 4" test "$(cat "$work/out")" = 4
    tool 0 "feed-build of a version not in the feed succeeds" feed-build "$work/rep.xml" 2.0.0
    check "and prints nothing" test ! -s "$work/out"
    tool 0 "republish-check accepts a greater build" republish-check "$work/rep.xml" 1.1.0 5
    check "it prints the replaced build" test "$(cat "$work/out")" = 4
    tool 1 "republish-check refuses an equal build" republish-check "$work/rep.xml" 1.1.0 4
    tool 1 "republish-check refuses an older version" republish-check "$work/rep.xml" 1.0.0 9
    tool 2 "republish-check with two arguments is refused" republish-check "$work/rep.xml" 1.1.0
}

test_latest_tag() {
    local out
    out=$(printf 'a1\trefs/tags/v0.1.0\nb2\trefs/tags/v0.1.10\nc3\trefs/tags/v0.1.9\nd4\trefs/tags/junk\ne5\trefs/tags/v1.0\nf6\trefs/tags/v01.0.0\ng7\trefs/tags/v0.1.2-beta\n' | "${dist_tool[@]}" latest-tag)
    check "latest-tag picks the highest x.y.z numerically" test "$out" = 0.1.10
    out=$(printf 'a1\trefs/tags/junk\n' | "${dist_tool[@]}" latest-tag)
    check "latest-tag prints nothing without a version tag" test -z "$out"
    out=$(printf '' | "${dist_tool[@]}" latest-tag)
    check "latest-tag accepts empty input" test -z "$out"
}

test_same_repo() {
    local https=https://github.com/example-owner/example-releases.git
    tool 0 "same-repo accepts the same URL" same-repo "$https" "$https"
    tool 0 "same-repo accepts the scp-style ssh form" same-repo "$https" git@github.com:example-owner/example-releases.git
    tool 0 "same-repo accepts the ssh:// form without .git" same-repo "$https" ssh://git@github.com/example-owner/example-releases
    tool 0 "same-repo ignores case and a trailing slash" same-repo "$https" https://GitHub.com/Example-Owner/Example-Releases/
    tool 0 "same-repo accepts when one of several URLs matches" same-repo "$https" /elsewhere.git git@github.com:example-owner/example-releases
    tool 0 "same-repo accepts a non-GitHub URL only verbatim" same-repo /tmp/r.git /tmp/r.git
    tool 1 "same-repo refuses another repo of the owner" same-repo "$https" git@github.com:example-owner/other-releases.git
    tool 1 "same-repo refuses another owner" same-repo "$https" https://github.com/other-owner/example-releases.git
    tool 1 "same-repo refuses another host" same-repo "$https" git@example.invalid:example-owner/example-releases.git
    tool 1 "same-repo refuses a repo whose name only starts the same" same-repo "$https" https://github.com/example-owner/example-releases-old.git
    tool 1 "same-repo refuses a non-GitHub URL that is not verbatim" same-repo /tmp/r.git /tmp/r
    tool 2 "same-repo without a URL to compare is refused" same-repo "$https"
}

latest_feed() { # <out> <item>...: a feed with these items (each "version build url length signature")
    local out=$1 entry v b u l g
    shift
    { echo '<?xml version="1.0"?>'
      echo '<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel>'
      for entry in "$@"; do
          read -r v b u l g <<< "$entry"
          echo "<item><sparkle:version>$b</sparkle:version><sparkle:shortVersionString>$v</sparkle:shortVersionString><enclosure url=\"$u\" length=\"$l\" sparkle:edSignature=\"$g\"/></item>"
      done
      echo '</channel></rss>'; } > "$out"
}

# sign_like_sparkle <in> <out> [length]: <in> with sign_update's warning after the XML declaration and its signature
# block appended (the signature is a fixed value; the length is the signed bytes', or [length]).
readonly SIGN_LIKE_SPARKLE='import sys
data = open(sys.argv[1], "rb").read()
decl_end = data.index(b"?>") + 2
data = data[:decl_end] + b"<!-- sparkle-sign-warning:\nIMPORTANT: signed.\n-->" + data[decl_end:]
length = sys.argv[3] if len(sys.argv) > 3 else str(len(data))
open(sys.argv[2], "wb").write(data + b"<!-- sparkle-signatures:\nedSignature: c2lnbmVk\nlength: " + length.encode() + b"\n-->\n")'
sign_like_sparkle() { python3 -I -c "$SIGN_LIKE_SPARKLE" "$@"; }

test_feed_signature() {
    sign_like_sparkle "$work/two.xml" "$work/signed.xml"
    tool 0 "feed-signature reads a signed feed" feed-signature "$work/signed.xml" "$work/part"
    check "it prints the edSignature" test "$(cat "$work/out")" = c2lnbmVk
    check "the signed part is the file up to the block" py 'import sys
data = open(sys.argv[1], "rb").read()
sys.exit(0 if open(sys.argv[2], "rb").read() == data[:data.index(b"<!-- sparkle-signatures:")] else 1)' \
        "$work/signed.xml" "$work/part"
    check "the signed part ends with </rss>" sh -c "tail -c 7 '$work/part' | grep -q '</rss>'"
    sign_like_sparkle "$work/two.xml" "$work/badlength.xml" 12
    tool 1 "a length that is not the signed bytes is refused" feed-signature "$work/badlength.xml" "$work/part"
    tool 1 "an unsigned feed is refused" feed-signature "$work/two.xml" "$work/part"
    sign_like_sparkle "$work/signed.xml" "$work/twice.xml"
    tool 1 "two signature blocks are refused" feed-signature "$work/twice.xml" "$work/part"
    { cat "$work/signed.xml"; echo "<!-- after -->"; } > "$work/after.xml"
    tool 1 "text after the block is refused" feed-signature "$work/after.xml" "$work/part"
    sed 's/^edSignature: .*$/edSig: x/' "$work/signed.xml" > "$work/nofield.xml"
    tool 1 "a block without edSignature is refused" feed-signature "$work/nofield.xml" "$work/part"
    tool 2 "feed-signature without an output path is a usage error" feed-signature "$work/signed.xml"
    add 0 "appcast-add starts from a signed feed" 1.2.0 6 resigned.xml --signature c2ln --feed "$work/signed.xml"
    check "the old signature block is dropped" sh -c "! grep -q 'sparkle-signatures' '$work/resigned.xml'"
    check "the old signing warning is dropped" sh -c "! grep -q 'sparkle-sign-warning' '$work/resigned.xml'"
    check "the feed keeps its items and adds the new one" items_are "$work/resigned.xml" "1.0.0/3 1.1.0/4 1.2.0/6"
}

test_feed_latest() {
    latest_feed "$work/latest.xml" "1.2.0 12 https://example.invalid/b.zip 20 c2lnMg==" "1.1.0 11 https://example.invalid/a.zip 10 c2lnMQ=="
    tool 0 "feed-latest reads a feed" feed-latest "$work/latest.xml"
    check "feed-latest picks the highest build, not the last item" \
        test "$(cat "$work/out")" = "$(printf '1.2.0\t12\thttps://example.invalid/b.zip\t20\tc2lnMg==')"
    latest_feed "$work/tie.xml" "1.2.0 12 https://example.invalid/b.zip 20 c2ln" "1.2.1 12 https://example.invalid/c.zip 20 c2ln"
    tool 1 "feed-latest refuses two items of the highest build" feed-latest "$work/tie.xml"
    latest_feed "$work/nobuild.xml" "1.2.0 x https://example.invalid/b.zip 20 c2ln"
    tool 1 "feed-latest refuses a feed without a numeric build" feed-latest "$work/nobuild.xml"
    latest_feed "$work/nosig.xml" "1.2.0 12 https://example.invalid/b.zip 20 "
    tool 1 "feed-latest refuses an item without a signature" feed-latest "$work/nosig.xml"
    echo '<html>not a feed</html>' > "$work/html.xml"
    tool 1 "feed-latest refuses a page that is not a feed" feed-latest "$work/html.xml"
    tool 2 "feed-latest without a feed is a usage error" feed-latest
}

test_versions
test_feed_latest
test_appcast
test_replace
test_feed_signature
test_latest_tag
test_same_repo

if [ "$failures" -eq 0 ]; then
    echo "test-dist-tool: all cases passed"
    exit 0
fi
echo "test-dist-tool: $failures case(s) failed"
exit 1
