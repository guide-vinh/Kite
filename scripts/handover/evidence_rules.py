"""H24 to H31: the hand-back's own answers. The script checks that each is complete and that what it names exists."""
import re

from model import MIN_REASON_WORDS, Finding, Row, is_reason, refuse

SURFACES = ("tree", "editor", "tab strip", "terminal", "Chat", "Welcome", "Dock", "menu bar", "menus", "shortcut")
STATES = ("closed", "minimised", "hidden", "full screen", "second window", "Split", "Tabs", "relaunch",
          "dark", "Vietnamese", "keyboard only")
QUOTE = re.compile(r"[\"“]([^\"“”]+)[\"”]")


class EvidenceRules:
    def __init__(self, brief, handback, references):
        self.brief, self.handback, self.references = brief, handback, references

    def _judged(self, identifier, key, judge):
        text = self.handback.answer(identifier)
        if not is_reason(text):
            return refuse(key, "no answer in HANDBACK.md")
        problems = self.references.problems(text) + judge(text)
        return Row("answered" if not problems else "", [Finding(key, problem) for problem in problems])

    def person_words(self):  # H24
        def judge(text):
            quotes = [quote for quote in QUOTE.findall(text) if len(quote.split()) >= MIN_REASON_WORDS]
            now = re.search(r"\bnow:(.*)", text, re.I | re.S)
            problems = [] if any(self.brief.says(quote) for quote in quotes) else ["no quote that is in BRIEF.md"]
            return problems + ([] if now and is_reason(now[1]) else ["no `now:` with what happens instead"])
        return self._judged("H24", "words", judge)

    def _each(self, names, text):
        """Every name needs `done [evidence]` or `ruled out, reason`; names may share one entry: `Dock, Welcome: ...`."""
        entries = {}
        for entry in text.split(";"):
            left, _, right = entry.partition(":")
            entries.update({name.strip().casefold(): right.strip() for name in left.split(",")})
        problems = []
        for name in names:
            value = entries.get(name.casefold())
            if not value:
                problems.append(f"{name}: not mentioned")
            elif value.startswith("done"):
                problems += [] if self.references.split(value) else [f"{name}: done, but nothing shows it"]
            elif not value.startswith("ruled out"):
                problems.append(f"{name}: {value[:60]}")
            elif not is_reason(value.removeprefix("ruled out")):
                problems.append(f"{name}: ruled out without a reason")
        return problems

    def surfaces(self):  # H25
        return self._judged("H25", "surfaces", lambda text: self._each(SURFACES, text))

    def states(self):  # H26
        return self._judged("H26", "states", lambda text: self._each(STATES, text))

    def old_features(self):  # H27
        def judge(text):
            rows = [part for target, part in self.references.split(text)
                    if target in self.references.run_rules.by_alias and part]
            return [] if rows else ["names no row of a run, e.g. [fix:tree/h1-drop]"]
        return self._judged("H27", "features", judge)

    def screenshots(self):  # H28
        def judge(text):
            problems = [] if self.references.has_image(text) else ["names no screenshot that exists"]
            defects = re.search(r"\bdefects:\s*(\S.*)", text, re.I | re.S)
            return problems + ([] if defects else ["no `defects:` with what is visibly wrong, or none"])
        return self._judged("H28", "screenshots", judge)

    def not_run(self):  # H29
        return self._judged("H29", "list", lambda text: [])

    def person_mac(self):  # H30
        def judge(text):
            return [] if re.match(r"kept\b", text, re.I) else [f"not kept: {text[:120]}"]
        return self._judged("H30", "mac", judge)

    def other_rules(self):  # H31
        return self._judged("H31", "rules", lambda text: [])
