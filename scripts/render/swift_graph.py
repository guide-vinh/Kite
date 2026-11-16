"""Swift source scanner for scripts/render/suites-for-changes.py (brief RV1-P2).

Not a Swift parser: a tokenizer that skips comments and string contents (string interpolations are scanned as code),
tracks braces, and finds declarations:
  - top level: struct/class/enum/protocol/actor/extension blocks, global func/var/let;
  - one level down (members): func/var/let/case/init/subscript/typealias and nested types, with `static`/`class`.
Every declaration has a line span. `code_lines` holds the lines that carry code (not blank, not only comments), so
a change to comments alone can be told apart from a code change.
"""

import re

TYPE_KEYWORDS = frozenset({"struct", "class", "enum", "protocol", "actor", "extension"})
MEMBER_KEYWORDS = frozenset({"func", "var", "let", "case", "init", "deinit", "subscript", "typealias",
                             "associatedtype"})
GLOBAL_KEYWORDS = frozenset({"func", "var", "let"})
# Words that may stand before a declaration keyword (walked back to find where a declaration starts).
MODIFIERS = frozenset({"static", "class", "final", "private", "fileprivate", "internal", "public", "open",
                       "override", "mutating", "nonmutating", "nonisolated", "lazy", "weak", "unowned", "dynamic",
                       "required", "convenience", "optional", "indirect", "isolated", "consuming", "borrowing",
                       "package", "set", "unsafe"})
# After `class`, these words mean a class member (`class func`), not a class declaration.
NOT_A_CLASS_NAME = MEMBER_KEYWORDS | MODIFIERS

_CODE = re.compile(r'\n|//[^\n]*|/\*|(#*)("""|")|@?[A-Za-z_][A-Za-z0-9_]*|`[^`\n]+`|\d[\w.]*|[^\s\w]')
_BLOCK = re.compile(r"\n|/\*|\*/")
_IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


class ParseError(Exception):
    """The file's braces or literals do not balance, so its declarations cannot be trusted."""


class Decl:
    """A declaration with its line span. `members` only for top-level type and extension blocks."""

    def __init__(self, kind, name, start, static=False):
        self.kind = kind            # "type", "protocol", "extension", "global", or a member keyword
        self.name = name
        self.names = [name]         # an extension's dotted name (`Layout.Radius`) or a `case a, b` list
        self.start = start
        self.end = start
        self.static = static
        self.conformance = False    # `extension X: P`
        self.constrained = False    # `extension X where …`
        self.header = frozenset()   # identifiers on the declaration's own line (its type, its initial value)
        self.members = []
        self.body_depth = None

    def contains(self, line):
        return self.start <= line <= self.end


class SwiftFile:
    """One scanned file: tokens, code lines, top-level declarations."""

    def __init__(self, path, text):
        self.path = path
        self.tokens, self.code_lines = tokenize(text)
        self.decls = parse(self.tokens)
        self.line_count = text.count("\n") + 1
        self.test_lines = self.attribute_lines("Test")
        self._identifiers = None

    def mentions(self, name):
        if self._identifiers is None:
            self._identifiers = {value for kind, value, _ in self.tokens if kind == "id"}
        return name in self._identifiers

    def declares_type(self):
        return any(d.kind in ("type", "protocol", "extension") for d in self.decls)

    def attribute_lines(self, name):
        return [line for kind, value, line in self.tokens if kind == "attr" and value == name]


def tokenize(text):
    """Tokens (kind, value, line) with kind id|attr|p (punctuation); the set of lines that carry code."""
    tokens, code_lines = [], set()
    pos, line, size = 0, 1, len(text)
    interpolations = []  # open string interpolations: [paren depth, string delimiter]
    while pos < size:
        match = _CODE.search(text, pos)
        if match is None:
            break
        token, pos = match.group(0), match.end()
        if token == "\n":
            line += 1
        elif token.startswith("//"):
            continue
        elif token == "/*":
            pos, line = _skip_block_comment(text, pos, line)
        elif match.group(2):
            code_lines.add(line)
            closing = match.group(2) + match.group(1)
            pos, line, opened = _skip_string(text, pos, line, closing, len(match.group(1)), code_lines)
            if opened:
                interpolations.append([0, closing])
        else:
            code_lines.add(line)
            if interpolations and token in "()":
                top = interpolations[-1]
                if token == "(":
                    top[0] += 1
                elif top[0] > 0:
                    top[0] -= 1
                else:
                    closing = interpolations.pop()[1]
                    pos, line, opened = _skip_string(text, pos, line, closing, closing.count("#"), code_lines)
                    if opened:
                        interpolations.append([0, closing])
                    continue
            tokens.append(_classify(token, line))
    if interpolations:
        raise ParseError("unterminated string interpolation")
    return tokens, code_lines


def _classify(token, line):
    if token.startswith("@"):
        return ("attr", token[1:], line)
    if token.startswith("`"):
        return ("id", token.strip("`"), line)
    if _IDENT.fullmatch(token):
        return ("id", token, line)
    return ("p", token, line)


def _skip_block_comment(text, pos, line):
    depth = 1
    while depth:
        match = _BLOCK.search(text, pos)
        if match is None:
            raise ParseError("unterminated block comment")
        pos = match.end()
        token = match.group(0)
        if token == "\n":
            line += 1
        else:
            depth += 1 if token == "/*" else -1
    return pos, line


def _skip_string(text, pos, line, closing, hashes, code_lines):
    """Skips string contents up to `closing`; stops after `\\(` (returns opened=True) so the caller scans it."""
    escape = "\\" + "#" * hashes
    pattern = re.compile("\n|" + re.escape(closing) + "|" + re.escape(escape) + r"(\()?")
    while True:
        match = pattern.search(text, pos)
        if match is None:
            raise ParseError("unterminated string")
        pos = match.end()
        token = match.group(0)
        if token == "\n":
            line += 1
            code_lines.add(line)
        elif token == closing:
            return pos, line, False
        elif match.group(1):
            return pos, line, True
        elif pos < len(text) and text[pos] != "\n":
            pos += 1  # the escaped character


def parse(tokens):
    """Top-level declarations with spans; members one level inside type and extension blocks."""
    decls, open_blocks, pending, depth = [], [], None, 0
    for index, (kind, value, line) in enumerate(tokens):
        if kind == "p" and value == "{":
            depth += 1
            if pending is not None:
                pending.body_depth = depth
                open_blocks.append(pending)
                pending = None
        elif kind == "p" and value == "}":
            if open_blocks and open_blocks[-1].body_depth == depth:
                open_blocks.pop().end = line
            depth -= 1
            if depth < 0:
                raise ParseError(f"unbalanced '}}' on line {line}")
        elif kind == "id" and pending is None:
            parent = open_blocks[-1] if open_blocks and open_blocks[-1].body_depth == depth else None
            if depth == 0 or parent is not None:
                pending = _declaration(tokens, index, parent, decls)
    if depth != 0 or open_blocks:
        raise ParseError("unbalanced '{'")
    _close_spans(decls, len(tokens) and tokens[-1][2])
    return decls


def _declaration(tokens, index, parent, decls):
    """Records the declaration starting at tokens[index], if any; returns a type block that waits for its '{'."""
    value = tokens[index][1]
    following = tokens[index + 1] if index + 1 < len(tokens) else ("p", "", 0)
    is_type = value in TYPE_KEYWORDS and following[0] == "id" and not (
        value == "class" and following[1] in NOT_A_CLASS_NAME)
    if parent is None and not is_type and value not in GLOBAL_KEYWORDS:
        return None
    if parent is not None and not is_type and value not in MEMBER_KEYWORDS:
        return None
    start, static = _statement_start(tokens, index)
    header = _line_identifiers(tokens, index)
    if is_type:
        kind = {"extension": "extension", "protocol": "protocol"}.get(value, "type")
        decl = Decl(kind, following[1], start, static)
        if kind == "extension":
            decl.names, decl.conformance = _extension_name(tokens, index + 1)
            decl.name = decl.names[-1]
            decl.constrained = "where" in header
    else:
        names = _member_names(tokens, index, value)
        if not names:
            return None
        decl = Decl(value if parent is not None else "global", names[0], start, static)
        decl.names = names
    decl.header = header
    (parent.members if parent is not None else decls).append(decl)
    return decl if is_type else None


def _line_identifiers(tokens, index):
    line, names = tokens[index][2], set()
    for kind, value, token_line in tokens[index:]:
        if token_line != line:
            break
        if kind == "id":
            names.add(value)
    return frozenset(names)


def _statement_start(tokens, index):
    start, static, back = tokens[index][2], False, index - 1
    while back >= 0 and (tokens[back][0] == "attr" or tokens[back][1] in MODIFIERS):
        static = static or tokens[back][1] in ("static", "class")
        start = tokens[back][2]
        back -= 1
    return start, static


def _extension_name(tokens, index):
    names = [tokens[index][1]]
    while index + 2 < len(tokens) and tokens[index + 1][1] == "." and tokens[index + 2][0] == "id":
        index += 2
        names.append(tokens[index][1])
    following = tokens[index + 1][1] if index + 1 < len(tokens) else ""
    return names, following == ":"


def _member_names(tokens, index, keyword):
    if keyword in ("init", "deinit", "subscript"):
        return [keyword]
    following = tokens[index + 1] if index + 1 < len(tokens) else ("p", "", 0)
    if following[0] != "id":
        return ["operator"] if keyword == "func" else []
    names = [following[1]]
    if keyword == "case":  # `case a, b = "b", c`: every name on the line at bracket depth 0
        depth, line = 0, following[2]
        for kind, value, token_line in tokens[index + 2:]:
            if token_line != line or value == "{":
                break
            depth += {"(": 1, "[": 1, ")": -1, "]": -1}.get(value, 0)
            if depth == 0 and kind == "p" and value == ",":
                names.append(None)
            elif names[-1] is None and kind == "id":
                names[-1] = value
        names = [name for name in names if name]
    return names


def _close_spans(decls, last_line):
    """Declarations without braces end where the next one starts; members end before their parent's '}'."""
    for position, decl in enumerate(decls):
        if decl.kind == "global":
            following = decls[position + 1].start - 1 if position + 1 < len(decls) else last_line
            decl.end = max(decl.start, following)
        if decl.members:
            _close_members(decl)


def _close_members(parent):
    members = sorted(parent.members, key=lambda member: member.start)
    for position, member in enumerate(members):
        if member.body_depth is None:  # not a nested type: runs up to the next member
            limit = members[position + 1].start - 1 if position + 1 < len(members) else parent.end - 1
            member.end = max(member.start, limit)
    parent.members = members
