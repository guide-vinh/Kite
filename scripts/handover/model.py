"""What the handover rules share: a finding, a judged row, and the word count that tells a reason from a filler."""
import re
from dataclasses import dataclass, field

PASS, FAIL, NOT_APPLICABLE = "PASS", "FAIL", "N/A"
MIN_REASON_WORDS = 3


@dataclass(frozen=True)
class Finding:
    """One reason to refuse. `key` is what an `Accepted:` line of the brief names: a path, a hosted row, a word."""
    key: str
    text: str


@dataclass
class Row:
    """The result of one id. A row with findings is FAIL; `note` says what was looked at."""
    note: str = ""
    findings: list = field(default_factory=list)
    debt: list = field(default_factory=list)
    reason: str = ""  # set only for N/A

    def status(self):
        if self.findings:
            return FAIL
        return NOT_APPLICABLE if self.reason else PASS


def refuse(key, text):
    return Row(findings=[Finding(key, text)])


def is_reason(text):
    """A written reason: at least MIN_REASON_WORDS words and no `<placeholder>` left over from the template."""
    return len(re.findall(r"\w+", text)) >= MIN_REASON_WORDS and not re.search(r"<[^<>]*>", text)
