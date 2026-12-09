"""Reads BRIEF.md (the Supervisor's) and HANDBACK.md (the Peer's) of a task folder."""
import re
from pathlib import Path

from model import is_reason

ANSWER = re.compile(r"^(?:[-*]\s+)?(H\d\d|UI):\s*(.*)$")
FIELD = re.compile(r"^(?:[-*]\s+)?(Tip|Run|Control|Transcript|Start|Paths|Accepted):\s*(.+)$")
NOT_APPLICABLE = re.compile(r"^N/A\b[\s,.:;-]*(.*)$", re.S)
REFERENCE = re.compile(r"\[([^\[\]\n]+)\](?!\()")
CAP = re.compile(r"hard cap\W{0,3}(\d+(?:\.\d+)?)\s*M", re.I)
BUDGET = re.compile(r"budget\W{0,3}(\d+(?:\.\d+)?)\s*M", re.I)


class Document:
    """`fields` holds every `Name: value` line, `answers` the text after each id up to the next id, field or heading."""

    def __init__(self, path):
        self.exists = Path(path).is_file()
        self.text = Path(path).read_text(errors="replace") if self.exists else ""
        self.fields, self.answers, self.repeated = {}, {}, set()
        current = None
        for line in self._lines():
            answer, field = ANSWER.match(line), FIELD.match(line)
            if answer:
                current = answer[1]
                if current in self.answers:
                    self.repeated.add(current)
                self.answers[current] = answer[2].strip()
            elif field:
                current = None
                self.fields.setdefault(field[1], []).append(field[2].strip())
            elif not line.strip() or line.startswith("#"):
                current = None
            elif current:
                self.answers[current] += " " + line.strip()

    def _lines(self):
        """The lines outside HTML comments, where the template keeps its instructions."""
        return re.sub(r"<!--.*?-->", "", self.text, flags=re.S).splitlines()

    def all(self, name):
        return [value for value in self.fields.get(name, []) if not re.search(r"<[^<>]*>", value)]

    def answer(self, name):
        """The answer's text; empty when it is missing or still holds a placeholder of the template."""
        text = self.answers.get(name, "")
        return "" if re.search(r"<[^<>]*>", text) else text

    def not_applicable(self, name):
        """The reason of an `N/A, reason` answer; "" for N/A without a reason; None when the answer is not N/A."""
        match = NOT_APPLICABLE.match(self.answer(name))
        return None if not match else match[1].strip() if is_reason(match[1]) else ""


class Brief(Document):
    def token_cap(self):
        match = CAP.search(self.text) or BUDGET.search(self.text)
        return float(match[1]) * 1e6 if match else None

    def accepted(self, identifier):
        """Key -> reason of `Accepted: <id> <key>: <reason>` lines."""
        found = {}
        for value in self.all("Accepted"):
            match = re.match(r"(H\d\d)\s+(.+?):\s+(.+)$", value)
            if match and match[1] == identifier and is_reason(match[3]):
                found[match[2]] = match[3]
        return found

    def says(self, quote):
        def plain(text):
            return " ".join(text.split()).casefold()
        return plain(quote) in plain(self.text)
