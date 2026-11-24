"""Generates the terminal cell-width table from the committed Unicode 15.0.0 data files (ADR 0031 D4, Q6).

Run from anywhere: `python3 -I scripts/generate-unicode-width.py` (or `make unicode-width`). Python 3 standard
library only; no network. `--check` regenerates in memory and exits 1 when the checked-in file differs (no write).

Width rules, first match wins:
1. General category Mn, Me or Cf -> 0 (the first token of each EastAsianWidth.txt comment field).
2. East Asian Width W or F -> 2; also the unlisted code points the file header says default to W.
3. Emoji_Presentation in emoji-data.txt -> 2.
4. Everything else, including A (ambiguous) -> 1.

Also listed (FR-TERM-50): the code points with the Emoji property in emoji-data.txt whose width above is 1, the
text-default emoji that U+FE0F (VS16) widens to 2 cells; and (brief KE-C) the Emoji_Modifier code points (skin
tones) and the Emoji_Modifier_Base code points, so a modifier after a base joins the base's cell.

Output: Packages/TerminalKit/Sources/TerminalCore/Unicode/UnicodeWidthTable.swift with sorted, merged,
non-overlapping first/last pairs for width 0, width 2, the narrow emoji, the emoji modifiers and their bases. The output is deterministic: a second
run changes nothing.
"""
import hashlib
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
UNICODE_VERSION = '15.0.0'
DATA_DIR = os.path.join(REPO, 'docs', 'third_party', 'unicode-' + UNICODE_VERSION)
EAST_ASIAN_WIDTH = 'EastAsianWidth.txt'
EMOJI_DATA = 'emoji-data.txt'
OUTPUT = os.path.join(
    REPO, 'Packages', 'TerminalKit', 'Sources', 'TerminalCore', 'Unicode', 'UnicodeWidthTable.swift'
)

# SHA-256 of the committed data files (docs/third_party/unicode-15.0.0/README.md).
EXPECTED_SHA256 = {
    EAST_ASIAN_WIDTH: '743e7bc435c04ab1a8459710b1c3cad56eedced5b806b4659b6e69b85d0adf2a',
    EMOJI_DATA: '29071dba22c72c27783a73016afb8ffaeb025866740791f9c2d0b55cc45a3470',
}

# Unlisted code points in these ranges default to W (EastAsianWidth.txt header). The script fails if the header
# no longer lists any of them.
DEFAULT_WIDE_RANGES = (
    (0x3400, 0x4DBF),
    (0x4E00, 0x9FFF),
    (0xF900, 0xFAFF),
    (0x20000, 0x2FFFD),
    (0x30000, 0x3FFFD),
)

ZERO_WIDTH_CATEGORIES = ('Mn', 'Me', 'Cf')
WIDE_EAST_ASIAN_WIDTHS = ('W', 'F')
EMOJI_PRESENTATION = 'Emoji_Presentation'
EMOJI = 'Emoji'
EMOJI_MODIFIER = 'Emoji_Modifier'
EMOJI_MODIFIER_BASE = 'Emoji_Modifier_Base'
CODE_POINT_COUNT = 0x110000
CATEGORY_PATTERN = re.compile(r'^(?:[A-Z][a-z]|L&)$')

NARROW = 1
ZERO = 0
WIDE = 2

# Output layout: pairs per line keep every line within MAX_COLUMNS (swiftformat --maxwidth 120).
INDENT = '    '
LITERAL_INDENT = INDENT * 2
MAX_COLUMNS = 120


def fail(message):
    sys.stderr.write('generate-unicode-width: ' + message + '\n')
    sys.exit(1)


def read_verified(name):
    path = os.path.join(DATA_DIR, name)
    try:
        with open(path, 'rb') as handle:
            data = handle.read()
    except OSError as error:
        fail('cannot read %s: %s' % (path, error))
    digest = hashlib.sha256(data).hexdigest()
    if digest != EXPECTED_SHA256[name]:
        fail('SHA-256 mismatch for %s: expected %s, got %s' % (path, EXPECTED_SHA256[name], digest))
    return data.decode('utf-8')


def parse_range(text, line_number, name):
    first, _, last = text.strip().partition('..')
    try:
        low = int(first, 16)
        high = int(last, 16) if last else low
    except ValueError:
        fail('%s:%d: bad code point range %r' % (name, line_number, text))
    if low > high or high >= CODE_POINT_COUNT:
        fail('%s:%d: bad code point range %r' % (name, line_number, text))
    return low, high


def check_default_wide_header(text):
    """Every default-W range must still appear in the header as `U+XXXX..U+YYYY`."""
    header = '\n'.join(line for line in text.splitlines() if line.startswith('#'))
    for low, high in DEFAULT_WIDE_RANGES:
        needle = 'U+%04X..U+%04X' % (low, high)
        if needle not in header:
            fail('%s header no longer lists the default-W range %s' % (EAST_ASIAN_WIDTH, needle))


def apply_east_asian_width(text, widths):
    for line_number, line in enumerate(text.splitlines(), start=1):
        data, hash_mark, comment = line.partition('#')
        if not data.strip():
            continue
        fields = data.split(';')
        if len(fields) != 2 or not hash_mark:
            fail('%s:%d: malformed data line' % (EAST_ASIAN_WIDTH, line_number))
        low, high = parse_range(fields[0], line_number, EAST_ASIAN_WIDTH)
        tokens = comment.split()
        if not tokens or not CATEGORY_PATTERN.match(tokens[0]):
            fail('%s:%d: no general category in the comment field' % (EAST_ASIAN_WIDTH, line_number))
        if tokens[0] in ZERO_WIDTH_CATEGORIES:
            width = ZERO
        elif fields[1].strip() in WIDE_EAST_ASIAN_WIDTHS:
            width = WIDE
        else:
            width = NARROW
        widths[low:high + 1] = bytes([width]) * (high - low + 1)


def apply_emoji_presentation(text, widths):
    found = False
    for line_number, line in enumerate(text.splitlines(), start=1):
        data = line.partition('#')[0]
        if not data.strip():
            continue
        fields = data.split(';')
        if len(fields) != 2:
            fail('%s:%d: malformed data line' % (EMOJI_DATA, line_number))
        if fields[1].strip() != EMOJI_PRESENTATION:
            continue
        found = True
        low, high = parse_range(fields[0], line_number, EMOJI_DATA)
        for code_point in range(low, high + 1):
            if widths[code_point] != ZERO:
                widths[code_point] = WIDE
    if not found:
        fail('%s has no %s lines' % (EMOJI_DATA, EMOJI_PRESENTATION))


def narrow_emoji(text, widths):
    """A bytearray with 1 at the code points that have the Emoji property and width 1."""
    marks = bytearray(CODE_POINT_COUNT)
    found = False
    for line_number, line in enumerate(text.splitlines(), start=1):
        data = line.partition('#')[0]
        if not data.strip():
            continue
        fields = data.split(';')
        if len(fields) != 2:
            fail('%s:%d: malformed data line' % (EMOJI_DATA, line_number))
        if fields[1].strip() != EMOJI:
            continue
        found = True
        low, high = parse_range(fields[0], line_number, EMOJI_DATA)
        for code_point in range(low, high + 1):
            if widths[code_point] == NARROW:
                marks[code_point] = 1
    if not found:
        fail('%s has no %s lines' % (EMOJI_DATA, EMOJI))
    return marks


def property_marks(text, name):
    """A bytearray with 1 at the code points that have the emoji-data.txt property `name`."""
    marks = bytearray(CODE_POINT_COUNT)
    found = False
    for line_number, line in enumerate(text.splitlines(), start=1):
        data = line.partition('#')[0]
        if not data.strip():
            continue
        fields = data.split(';')
        if len(fields) != 2:
            fail('%s:%d: malformed data line' % (EMOJI_DATA, line_number))
        if fields[1].strip() != name:
            continue
        found = True
        low, high = parse_range(fields[0], line_number, EMOJI_DATA)
        marks[low:high + 1] = bytes([1]) * (high - low + 1)
    if not found:
        fail('%s has no %s lines' % (EMOJI_DATA, name))
    return marks


def compute_widths():
    """The width of every code point, the narrow-emoji marks, the modifier marks and the modifier-base marks."""
    east_asian_width = read_verified(EAST_ASIAN_WIDTH)
    emoji_data = read_verified(EMOJI_DATA)
    check_default_wide_header(east_asian_width)
    widths = bytearray([NARROW]) * CODE_POINT_COUNT
    for low, high in DEFAULT_WIDE_RANGES:
        widths[low:high + 1] = bytes([WIDE]) * (high - low + 1)
    apply_east_asian_width(east_asian_width, widths)
    apply_emoji_presentation(emoji_data, widths)
    return (
        widths,
        narrow_emoji(emoji_data, widths),
        property_marks(emoji_data, EMOJI_MODIFIER),
        property_marks(emoji_data, EMOJI_MODIFIER_BASE),
    )


def ranges_of(widths, value):
    """Sorted, merged, non-overlapping (first, last) ranges of code points whose width is `value`."""
    ranges = []
    start = None
    for code_point in range(CODE_POINT_COUNT):
        if widths[code_point] == value:
            if start is None:
                start = code_point
        elif start is not None:
            ranges.append((start, code_point - 1))
            start = None
    if start is not None:
        ranges.append((start, CODE_POINT_COUNT - 1))
    return ranges


def literal_lines(ranges):
    lines = []
    current = LITERAL_INDENT
    for low, high in ranges:
        pair = '0x%04X, 0x%04X,' % (low, high)
        candidate = pair if current == LITERAL_INDENT else ' ' + pair
        if len(current) + len(candidate) > MAX_COLUMNS:
            lines.append(current)
            current = LITERAL_INDENT + pair
        else:
            current += candidate
    if current != LITERAL_INDENT:
        lines.append(current)
    return lines


def array_lines(name, doc, ranges):
    lines = [INDENT + '/// ' + doc + ' (%d ranges).' % len(ranges)]
    lines.append(INDENT + 'static let ' + name + ': ContiguousArray<UInt32> = [')
    lines += literal_lines(ranges)
    lines.append(INDENT + ']')
    return lines


def render(computed):
    widths, emoji, modifiers, modifier_bases = computed
    lines = [
        '// Generated by scripts/generate-unicode-width.py from Unicode %s — do not edit.' % UNICODE_VERSION,
        '// Sources: docs/third_party/unicode-%s/%s and %s (Unicode License V3).'
        % (UNICODE_VERSION, EAST_ASIAN_WIDTH, EMOJI_DATA),
        '',
        '/// Cell widths of Unicode scalars that are not 1, as sorted, merged, non-overlapping ranges stored as',
        '/// first/last pairs: `[first0, last0, first1, last1, …]` (ADR 0031 D4), and the narrow emoji (FR-TERM-50).',
        'enum UnicodeWidthTable {',
    ]
    lines += array_lines('zeroWidth', 'General category Mn, Me or Cf', ranges_of(widths, ZERO))
    lines.append('')
    lines += array_lines(
        'doubleWidth', 'East Asian Width W or F (also default W) or Emoji_Presentation', ranges_of(widths, WIDE)
    )
    lines.append('')
    lines += array_lines(
        'narrowEmoji', 'Emoji property, width 1: the text-default emoji that VS16 widens', ranges_of(emoji, 1)
    )
    lines.append('')
    lines += array_lines('emojiModifier', 'Emoji_Modifier: the skin tones', ranges_of(modifiers, 1))
    lines.append('')
    lines += array_lines(
        'emojiModifierBase', 'Emoji_Modifier_Base: the emoji a skin tone joins', ranges_of(modifier_bases, 1)
    )
    lines.append('}')
    return '\n'.join(lines) + '\n'


def main(arguments):
    check = arguments == ['--check']
    if arguments and not check:
        fail('usage: generate-unicode-width.py [--check]')
    output = render(compute_widths())
    if check:
        try:
            with open(OUTPUT, 'r', encoding='utf-8') as handle:
                current = handle.read()
        except OSError:
            current = None
        if current != output:
            fail('%s is out of date; run make unicode-width' % OUTPUT)
        return
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, 'w', encoding='utf-8') as handle:
        handle.write(output)


if __name__ == '__main__':
    main(sys.argv[1:])
