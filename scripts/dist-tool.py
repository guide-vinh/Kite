"""Pure helpers of `make dist` (scripts/dist.sh, brief N1a): version checks and the Sparkle appcast. No network, no
keychain; reads and writes only the files named on the command line.

Usage:
  python3 -I scripts/dist-tool.py check-version <new> <current>
      exit 0 if <new> is x.y.z (digits, no leading zeros) and not lower than <current> (also x.y.z; equal is
      accepted, so the first release can ship the version already in project.yml).
  python3 -I scripts/dist-tool.py marketing-version <project.yml>
      prints the value of the one MARKETING_VERSION line.
  python3 -I scripts/dist-tool.py write-marketing-version <project.yml> <version>
      writes <version> into that line only (keeping indentation and quoting), only if it is not lower than the value (equal: no-op).
  python3 -I scripts/dist-tool.py latest-tag
      reads `git ls-remote --tags --refs` output on stdin and prints the highest vX.Y.Z tag as x.y.z (nothing if
      there is none; tags that are not exactly v + x.y.z are ignored).
  python3 -I scripts/dist-tool.py appcast-new --out <feed> --title <app> --link <feed url>
      writes a new, empty feed (the first commit of the releases repo); refused if <feed> exists.
  python3 -I scripts/dist-tool.py appcast-add --out <feed> --item-out <item> --title <app> --link <feed url>
          --version <x.y.z> --build <n> --url <download url> --length <bytes> --min-system <x.y>
          (--signature <ed25519 base64> | --unsigned) [--feed <existing feed>] [--pub-date <RFC 822 date>]
          [--replace]
      writes the new <item> to --item-out and the feed with that item added before </channel> to --out. Without
      --feed (or when that file is missing) the item goes into a new, empty feed. Refused (exit 1, nothing written):
      a feed that is not an RSS 2.0 feed with one channel, a version already in the feed, a build number not greater
      than every build in it. --unsigned marks the signature visibly as not signed (dry runs; never publish it).
      --replace (a republish): the item of that version is replaced in place instead of added; the feed must have
      exactly one item of the version, it must be the highest version in the feed, and the build must be greater than
      every build in it (the replaced one included); the other items are kept byte for byte.
  python3 -I scripts/dist-tool.py feed-build <feed> <x.y.z>
      prints the sparkle:version of the item of that version (nothing if there is none). A plain text scan of the
      items, so a partial feed is fine; exit 1 if the feed has more than one item of that version.
  python3 -I scripts/dist-tool.py republish-check <feed> <x.y.z> <build>
      the checks of appcast-add --replace without writing anything; prints the build of the item it would replace.
  python3 -I scripts/dist-tool.py feed-latest <feed>
      prints the item Sparkle offers first, the one with the highest sparkle:version (build), as five tab-separated
      fields: shortVersionString, build, enclosure url, enclosure length, sparkle:edSignature (used by
      scripts/feed-probe.sh on the published feed). Refused (exit 1): not one RSS 2.0 channel, no item with a numeric
      build, two items with the highest build, an enclosure without url, length or signature.
  python3 -I scripts/dist-tool.py feed-signature <feed> <signed part out>
      the EdDSA signature Sparkle's `sign_update <feed>` embedded at the end of a signed feed (the
      `<!-- sparkle-signatures: ... -->` block, SURequireSignedFeed): prints the edSignature and writes the bytes it
      signs (the file up to that block, whose length the block states) to <signed part out>, for
      scripts/ed25519-verify.py. Refused (exit 1): no block, more than one, text after it, or a length that is not
      the size of the bytes before it. appcast-add drops such a block (and sign_update's warning comment) from the
      --feed it starts from: the feed it writes is unsigned until sign_update signs it again.
  python3 -I scripts/dist-tool.py same-repo <expected url> <url>...
      exit 0 if one <url> names the same repository as <expected>: the same string or, for GitHub remotes, the same
      owner/repo (case ignored) in any of the forms https://github.com/o/r, git@github.com:o/r and
      ssh://git@github.com/o/r, with or without .git. Lets dist.sh accept a clone whose origin a url.insteadOf rule
      rewrites (https to ssh) while still refusing a clone of another repository.

Exit status: 0 on success, 1 on a refused input, 2 on bad arguments.
"""

import argparse
import email.utils
import os
import re
import sys
import tempfile
import xml.etree.ElementTree as ElementTree
from xml.sax.saxutils import escape

SPARKLE_NS = "http://www.andymatuschak.org/xml-namespaces/sparkle"
VERSION = re.compile(r"^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$")
MARKETING = re.compile(r'^(?P<head>\s*MARKETING_VERSION:\s*)(?P<quote>"?)(?P<value>[^"\s#]*)(?P=quote)(?P<tail>\s*)$')
MARKETING_KEY = re.compile(r"^\s*MARKETING_VERSION:")
UNSIGNED_SIGNATURE = "NOT-SIGNED-DRY-RUN"
CHANNEL_END = "</channel>"
ITEM_INDENT = "        "
ITEM_SPAN = re.compile(r"<item>.*?</item>", re.S)
ITEM_VERSION = re.compile(r"<sparkle:shortVersionString>\s*([^<]*?)\s*</sparkle:shortVersionString>")
ITEM_BUILD = re.compile(r"<sparkle:version>\s*([^<]*?)\s*</sparkle:version>")
# What sign_update embeds in a signed feed: a warning comment after the XML declaration and the signature block at the
# end ("<!-- sparkle-signatures:\nedSignature: <base64>\nlength: <bytes>\n-->").
SIGN_WARNING = re.compile(r"<!-- sparkle-sign-warning:.*?-->\n?", re.S)
SIGNATURE_BLOCK = re.compile(rb"<!-- sparkle-signatures:\n(?P<fields>.*?)-->\n?", re.S)
SIGNATURE_FIELD = re.compile(rb"^(edSignature|length): (\S+)$")
GITHUB_REMOTE = re.compile(
    r"^(?:https?://(?:[^@/]+@)?github\.com/|ssh://(?:[^@/]+@)?github\.com(?::[0-9]+)?/|[^@/:]+@github\.com:)"
    r"(?P<owner>[A-Za-z0-9-]+)/(?P<repo>[A-Za-z0-9._-]+?)(?:\.git)?/?$",
    re.I,
)


class DistError(Exception):
    pass


def parse_version(text):
    match = VERSION.match(text)
    if not match:
        raise DistError(f"not an x.y.z version: {text!r}")
    return tuple(int(part) for part in match.groups())


def check_version(new, current):
    if parse_version(new) < parse_version(current):
        raise DistError(f"version {new} is lower than the current version {current}")


def latest_tag(listing):
    best = None
    for line in listing.splitlines():
        ref = line.split("\t")[-1].strip()
        if not ref.startswith("refs/tags/v"):
            continue
        text = ref[len("refs/tags/v"):]
        if VERSION.match(text) and (best is None or parse_version(text) > parse_version(best)):
            best = text
    return best


def read_text(path):
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read()


def write_text(path, text):
    folder = os.path.dirname(os.path.abspath(path))
    handle = tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="", dir=folder, delete=False)
    with handle:
        handle.write(text)
    if os.path.exists(path):
        os.chmod(handle.name, os.stat(path).st_mode & 0o7777)
    else:
        os.chmod(handle.name, 0o644)
    os.replace(handle.name, path)


def locate_marketing(lines):
    indices = [i for i, line in enumerate(lines) if MARKETING_KEY.match(line)]
    if len(indices) != 1:
        raise DistError(f"{len(indices)} MARKETING_VERSION lines, expected one")
    match = MARKETING.match(lines[indices[0]].rstrip("\r\n"))
    if not match:
        raise DistError("the MARKETING_VERSION line cannot be read")
    parse_version(match.group("value"))
    return indices[0], match


def marketing_version(path):
    _, match = locate_marketing(read_text(path).splitlines(keepends=True))
    return match.group("value")


def write_marketing_version(path, version):
    lines = read_text(path).splitlines(keepends=True)
    index, match = locate_marketing(lines)
    check_version(version, match.group("value"))
    if version == match.group("value"):
        return
    ending = lines[index][len(lines[index].rstrip("\r\n")):]
    quote = match.group("quote")
    lines[index] = f"{match.group('head')}{quote}{version}{quote}{match.group('tail')}{ending}"
    write_text(path, "".join(lines))


def attribute(value):
    return escape(value, {'"': "&quot;"})


def empty_feed(title, link):
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        f'<rss version="2.0" xmlns:sparkle="{SPARKLE_NS}">\n'
        "    <channel>\n"
        f"        <title>{escape(title)}</title>\n"
        f"        <link>{escape(link)}</link>\n"
        f"        <description>{escape(title)} updates</description>\n"
        "        <language>en</language>\n"
        "    </channel>\n"
        "</rss>\n"
    )


def appcast_item(args):
    signature = UNSIGNED_SIGNATURE if args.unsigned else args.signature
    comment = ["<!-- DRY RUN: not signed with sign_update; never publish this item -->"] if args.unsigned else []
    pub_date = args.pub_date or email.utils.formatdate(usegmt=True)
    lines = comment + [
        "<item>",
        f"    <title>Version {escape(args.version)}</title>",
        f"    <pubDate>{escape(pub_date)}</pubDate>",
        f"    <sparkle:version>{escape(args.build)}</sparkle:version>",
        f"    <sparkle:shortVersionString>{escape(args.version)}</sparkle:shortVersionString>",
        f"    <sparkle:minimumSystemVersion>{escape(args.min_system)}</sparkle:minimumSystemVersion>",
        "    <enclosure",
        f'        url="{attribute(args.url)}"',
        f'        sparkle:edSignature="{attribute(signature)}"',
        f'        length="{attribute(args.length)}"',
        '        type="application/octet-stream" />',
        "</item>",
    ]
    return "".join(f"{ITEM_INDENT}{line}\n" for line in lines)


def existing_releases(feed):
    """Returns the (versions, builds) already in the feed; refuses anything that is not one RSS 2.0 channel."""
    try:
        root = ElementTree.fromstring(feed)
    except ElementTree.ParseError as error:
        raise DistError(f"the feed is not well-formed XML: {error}") from error
    channels = root.findall("channel")
    if root.tag != "rss" or len(channels) != 1 or feed.count(CHANNEL_END) != 1:
        raise DistError("the feed is not an RSS 2.0 feed with exactly one channel")
    versions, builds = set(), []
    for item in channels[0].findall("item"):
        versions.add((item.findtext(f"{{{SPARKLE_NS}}}shortVersionString") or "").strip())
        build = (item.findtext(f"{{{SPARKLE_NS}}}version") or "").strip()
        if build.isdigit():
            builds.append(int(build))
    return versions, builds


def insert_item(feed, item):
    index = feed.rindex(CHANNEL_END)
    line_start = feed.rfind("\n", 0, index) + 1
    if feed[line_start:index].strip():
        line_start = index
    return feed[:line_start] + item + feed[line_start:]


def item_spans(feed, version):
    """The (start, end, build) text spans of the items whose shortVersionString is <version>."""
    spans = []
    for match in ITEM_SPAN.finditer(feed):
        found = ITEM_VERSION.search(match.group(0))
        if found and found.group(1) == version:
            build = ITEM_BUILD.search(match.group(0))
            spans.append((match.start(), match.end(), build.group(1) if build else ""))
    return spans


def feed_build(feed, version):
    spans = item_spans(feed, version)
    if len(spans) > 1:
        raise DistError(f"the feed has {len(spans)} items of version {version}")
    return spans[0][2] if spans else ""


def republish_check(feed, version, build):
    """Refuses a republish unless the feed has one item of <version>, the highest version, and <build> is greater
    than every build in the feed; returns that item's (start, end, build)."""
    versions, builds = existing_releases(feed)
    spans = item_spans(feed, version)
    if version not in versions or len(spans) != 1:
        raise DistError(f"the feed has {len(spans)} items of version {version}; a republish replaces exactly one")
    highest = max(parse_version(v) for v in versions if VERSION.match(v))
    if parse_version(version) != highest:
        raise DistError(f"version {version} is not the latest version in the feed; only the latest is republished")
    if builds and int(build) <= max(builds):
        raise DistError(f"build {build} is not greater than build {max(builds)} in the feed")
    return spans[0]


def feed_latest(feed):
    """(version, build, url, length, signature) of the item with the highest numeric sparkle:version."""
    existing_releases(feed)
    channel = ElementTree.fromstring(feed).find("channel")
    best, tied = None, False
    for item in channel.findall("item"):
        build = (item.findtext(f"{{{SPARKLE_NS}}}version") or "").strip()
        if not build.isdigit() or not build.isascii():
            continue
        if best is None or int(build) > int(best[1]):
            best, tied = (item, build), False
        elif int(build) == int(best[1]):
            tied = True
    if best is None:
        raise DistError("the feed has no item with a numeric sparkle:version")
    if tied:
        raise DistError(f"the feed has more than one item of build {best[1]}")
    item, build = best
    version = (item.findtext(f"{{{SPARKLE_NS}}}shortVersionString") or "").strip()
    enclosure = item.find("enclosure")
    values = [] if enclosure is None else [
        enclosure.get("url", ""), enclosure.get("length", ""), enclosure.get(f"{{{SPARKLE_NS}}}edSignature", "")]
    if len(values) != 3 or not all(values) or not values[1].isdigit():
        raise DistError(f"the item of build {build} has no enclosure with url, length and sparkle:edSignature")
    return [version, build] + values


def replace_item(feed, span, item):
    """Puts <item> (whole indented lines) in place of the lines of the old item."""
    start, end, _ = span
    line_start = feed.rfind("\n", 0, start) + 1
    if feed[line_start:start].strip():
        line_start = start
    line_end = feed.find("\n", end)
    line_end = line_end + 1 if line_end >= 0 and not feed[end:line_end].strip() else end
    return feed[:line_start] + item + feed[line_end:]


def replace_into(feed, args, item):
    span = republish_check(feed, args.version, args.build)
    result = replace_item(feed, span, item)
    versions, _ = existing_releases(result)
    if len(item_spans(result, args.version)) != 1 or args.version not in versions:
        raise DistError("the replaced feed does not have exactly one item of the version")
    return result


def unsigned_feed(feed):
    """<feed> without sign_update's warning comment and signature block (the new feed is signed again)."""
    feed = SIGN_WARNING.sub("", feed)
    return SIGNATURE_BLOCK.sub(b"", feed.encode("utf-8")).decode("utf-8")


def feed_signature(data):
    """(signature, signed bytes) of a feed sign_update signed: one signature block, at the end."""
    blocks = list(SIGNATURE_BLOCK.finditer(data))
    if len(blocks) != 1:
        raise DistError(f"the feed has {len(blocks)} sparkle-signatures blocks; a signed feed has exactly one")
    block = blocks[0]
    if data[block.end():].strip():
        raise DistError("the feed has text after its sparkle-signatures block")
    fields = {}
    for line in block.group("fields").splitlines():
        match = SIGNATURE_FIELD.match(line.strip())
        if not match or match.group(1) in fields:
            raise DistError("the sparkle-signatures block is not one edSignature and one length line")
        fields[match.group(1)] = match.group(2)
    length = fields.get(b"length", b"")
    if set(fields) != {b"edSignature", b"length"} or not length.isdigit():
        raise DistError("the sparkle-signatures block needs an edSignature and a length")
    if int(length) != block.start():
        raise DistError(f"the signed length {int(length)} is not the {block.start()} bytes before the signature")
    return fields[b"edSignature"].decode("ascii"), data[:block.start()]


def appcast_add(args):
    if not args.build.isdigit() or not args.build.isascii() or int(args.build) < 1:
        raise DistError(f"the build number must be a positive integer: {args.build!r}")
    if not args.length.isdigit() or not args.length.isascii():
        raise DistError(f"the length must be a number of bytes: {args.length!r}")
    if args.feed and os.path.exists(args.feed):
        feed = unsigned_feed(read_text(args.feed))
    else:
        feed = empty_feed(args.title, args.link)
    item = appcast_item(args)
    if args.replace:
        result = replace_into(feed, args, item)
    else:
        versions, builds = existing_releases(feed)
        if args.version in versions:
            raise DistError(f"version {args.version} is already in the feed")
        if builds and int(args.build) <= max(builds):
            raise DistError(f"build {args.build} is not greater than build {max(builds)} in the feed")
        result = insert_item(feed, item)
        existing_releases(result)
    write_text(args.item_out, item)
    write_text(args.out, result)


class UsageError(Exception):
    pass


class QuietParser(argparse.ArgumentParser):
    def error(self, message):
        raise UsageError(message)


def appcast_parser():
    parser = QuietParser(prog="dist-tool.py appcast-add", add_help=False)
    for name in ("--out", "--item-out", "--title", "--link", "--version", "--build", "--url", "--length",
                 "--min-system"):
        parser.add_argument(name, required=True)
    parser.add_argument("--feed")
    parser.add_argument("--pub-date")
    parser.add_argument("--replace", action="store_true")
    signature = parser.add_mutually_exclusive_group(required=True)
    signature.add_argument("--signature")
    signature.add_argument("--unsigned", action="store_true")
    return parser


def new_feed_parser():
    parser = QuietParser(prog="dist-tool.py appcast-new", add_help=False)
    for name in ("--out", "--title", "--link"):
        parser.add_argument(name, required=True)
    return parser


def github_identity(url):
    """owner/repo (lowercase) of a GitHub remote URL, or None for any other URL."""
    match = GITHUB_REMOTE.match(url.strip())
    return f"{match['owner']}/{match['repo']}".lower() if match else None


def same_repo(expected, urls):
    identity = github_identity(expected)
    for url in urls:
        if url == expected or (identity is not None and github_identity(url) == identity):
            return
    raise DistError(f"{' or '.join(urls)} is not the repository {expected}")


def run(argv):
    command, rest = (argv[1], argv[2:]) if len(argv) > 1 else ("", [])
    if command == "check-version" and len(rest) == 2:
        check_version(rest[0], rest[1])
    elif command == "marketing-version" and len(rest) == 1:
        print(marketing_version(rest[0]))
    elif command == "write-marketing-version" and len(rest) == 2:
        parse_version(rest[1])
        write_marketing_version(rest[0], rest[1])
    elif command == "latest-tag" and not rest:
        best = latest_tag(sys.stdin.read())
        if best:
            print(best)
    elif command == "feed-build" and len(rest) == 2:
        parse_version(rest[1])
        build = feed_build(read_text(rest[0]), rest[1])
        if build:
            print(build)
    elif command == "republish-check" and len(rest) == 3:
        parse_version(rest[1])
        if not rest[2].isdigit() or not rest[2].isascii():
            raise DistError(f"the build number must be a positive integer: {rest[2]!r}")
        print(republish_check(read_text(rest[0]), rest[1], rest[2])[2])
    elif command == "feed-latest" and len(rest) == 1:
        print("\t".join(feed_latest(read_text(rest[0]))))
    elif command == "feed-signature" and len(rest) == 2:
        with open(rest[0], "rb") as handle:
            signature, signed = feed_signature(handle.read())
        with open(rest[1], "wb") as handle:
            handle.write(signed)
        print(signature)
    elif command == "same-repo" and len(rest) >= 2:
        same_repo(rest[0], rest[1:])
    elif command == "appcast-new":
        args = new_feed_parser().parse_args(rest)
        if os.path.exists(args.out):
            raise DistError(f"{args.out} exists already")
        write_text(args.out, empty_feed(args.title, args.link))
    elif command == "appcast-add":
        args = appcast_parser().parse_args(rest)
        if args.signature is not None and not args.signature.strip():
            raise UsageError("--signature is empty")
        appcast_add(args)
    else:
        raise UsageError("unknown command or wrong number of arguments")


def main(argv):
    try:
        run(argv)
    except UsageError as error:
        print(f"dist-tool: {error}\n\n{__doc__.strip()}", file=sys.stderr)
        return 2
    except (OSError, UnicodeDecodeError, DistError) as error:
        print(f"dist-tool: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
