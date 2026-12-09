"""A small reader of Swift text: code without comments and string contents, so that rules do not match inside them."""
import re
from bisect import bisect_right
from dataclasses import dataclass

STRING_START = re.compile(r'(#*)("""|")')
FUNCTION = re.compile(r"\b(?:func\s+(?P<name>[^\s(<]+)|(?P<init>init)\b[?!]?)\s*(?:<[^({]*>)?\s*\(")
NEXT_DECLARATION = re.compile(r"\b(?:func|var|let|init|case|static|subscript|associatedtype|typealias|struct|class|enum)\b")
CALL_BEFORE_INIT = re.compile(r"\.\s*$")
TYPE = re.compile(r"(?P<before>(?:^|(?<=\n))[^\n{}]*?)\b(?:class|struct|enum|actor|protocol)\s+(?P<name>[A-Z]\w*)")


@dataclass(frozen=True)
class Literal:
    start: int
    line: int
    text: str


@dataclass(frozen=True)
class Function:
    key: str
    first: int
    last: int

    @property
    def length(self):
        return self.last - self.first + 1


class SwiftSource:
    """`code` has the text's length and line breaks; comments and string contents are blank in it."""

    def __init__(self, text):
        self.text = text
        self.line_starts = [0] + [match.end() for match in re.finditer("\n", text)]
        self.literals, self.comments = [], {}
        self._code = list(text)
        self._scan(0, in_interpolation=False)
        self.code = "".join(self._code)
        self.code_lines = self.code.split("\n")

    def line(self, offset):
        return bisect_right(self.line_starts, offset)

    def _blank(self, start, end):
        for index in range(start, end):
            if self._code[index] != "\n":
                self._code[index] = " "

    def _scan(self, index, in_interpolation):
        depth = 0
        while index < len(self.text):
            character = self.text[index]
            if self.text.startswith(("//", "/*"), index):
                index = self._comment(index)
                continue
            string = STRING_START.match(self.text, index) if character in '#"' else None
            if string:
                index = self._string(index, string)
                continue
            if in_interpolation and character == ")" and depth == 0:
                return index + 1
            depth += (character == "(") - (character == ")")
            index += 1
        return index

    def _comment(self, start):
        if self.text.startswith("//", start):
            end = self.text.find("\n", start)
            end = len(self.text) if end < 0 else end
        else:
            end, depth = start, 0
            for mark in re.compile(r"/\*|\*/").finditer(self.text, start):
                depth += 1 if mark.group() == "/*" else -1
                end = mark.end()
                if depth == 0:
                    break
            end = end if depth == 0 else len(self.text)
        for offset, part in enumerate(self.text[start:end].split("\n")):
            number = self.line(start) + offset
            self.comments[number] = self.comments.get(number, "") + part
        self._blank(start, end)
        return end

    def _string(self, start, opening):
        hashes, quote = opening.groups()
        index = content = opening.end()
        closing, escape = quote + hashes, "\\" + hashes
        while index < len(self.text) and not self.text.startswith(closing, index):
            if self.text.startswith(escape + "(", index):
                self._blank(index, index + len(escape))
                index = self._scan(index + len(escape) + 1, in_interpolation=True)
            elif self.text.startswith(escape, index):
                self._blank(index, min(index + len(escape) + 1, len(self.text)))
                index += len(escape) + 1
            elif self.text[index] == "\n" and quote == '"':
                break  # not a string after all (a quote in a regex literal): go on with the next line
            else:
                self._blank(index, index + 1)
                index += 1
        self.literals.append(Literal(start, self.line(start), self.text[content:index]))
        return min(index + len(closing), len(self.text)) if self.text.startswith(closing, index) else index

    def _closing(self, start, pair):
        depth = 0
        for mark in re.compile("[" + re.escape(pair) + "]").finditer(self.code, start):
            depth += 1 if mark.group() == pair[0] else -1
            if depth == 0:
                return mark.start()
        return None

    def _body(self, parenthesis):
        """Where the body after a parameter list opens; None for a requirement or a call without one."""
        brace = self.code.find("{", parenthesis)
        header = self.code[parenthesis + 1:brace]
        return None if brace < 0 or "}" in header or NEXT_DECLARATION.search(header) else brace

    def functions(self):
        found = []
        for match in FUNCTION.finditer(self.code):
            if match["init"] and CALL_BEFORE_INIT.search(self.code, max(0, match.start() - 2), match.start()):
                continue  # `self.init(`
            parenthesis = self._closing(match.end() - 1, "()")
            brace = self._body(parenthesis) if parenthesis else None
            end = self._closing(brace, "{}") if brace else None
            if end:
                labels = re.sub(r"\s+", "", self.code[match.start():parenthesis + 1])
                found.append(Function(labels, self.line(match.start()), self.line(end)))
        return found

    def types(self):
        """Name -> line of every type at the top level that other files can see."""
        found, depth, last = {}, 0, 0
        for match in TYPE.finditer(self.code):
            start = match.start("name")
            depth += self.code.count("{", last, start) - self.code.count("}", last, start)
            last = start
            if depth == 0 and not re.search(r"\b(private|fileprivate)\b", match["before"]):
                found[match["name"]] = self.line(start)
        return found

    def has_comment_near(self, number, above):
        return any(line in self.comments for line in range(number - above, number + 1))
