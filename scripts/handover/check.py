"""The handover check; see scripts/handover-check.sh for its use and docs/process/handover-checklist.md for the ids."""
import argparse
import sys
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # python3 -I leaves it out

from code_rules import CodeRules  # noqa: E402
from documents import Brief, Document  # noqa: E402
from evidence_rules import EvidenceRules  # noqa: E402
from model import FAIL, NOT_APPLICABLE, Row, refuse  # noqa: E402
from references import References  # noqa: E402
from repository import UI_CODE, Repository  # noqa: E402
from run_rules import RunRules  # noqa: E402
from task_rules import TaskRules  # noqa: E402

# Ids a hand-back may answer with `N/A, reason`. The UI ids only when the branch changes no UI code; then one `UI:` line
# answers them all.
REASON_ALLOWED = {"H11", "H12", "H13", "H22", "H24"}
UI_IDS = {"H19", "H20", "H21", "H25", "H26", "H27", "H28"}


def rules_of(repo, base, commit, brief, handback, work):
    start = repo.git("merge-base", base, commit).strip()
    changes = repo.changes(start, commit)
    code, runs = CodeRules(repo, start, commit, changes), RunRules(repo, commit, handback)
    task = TaskRules(repo, base, commit, changes, brief, handback)
    references = References(repo, commit, work, runs)
    evidence = EvidenceRules(brief, handback, references)
    judges = [
        lambda: documents(brief, handback, repo, commit),
        code.source_guards, code.file_length, code.function_length, code.one_type, code.forbidden, code.machine_paths,
        code.user_text, code.optional_try, code.dependencies, code.shortcuts,
        task.tests, task.spec, task.decision, task.gate, task.clean_tree, task.contains_base, task.commits, task.paths,
        runs.rows, runs.app_code, runs.standard_list, lambda: runs.control(references), task.tokens,
        evidence.person_words, evidence.surfaces, evidence.states, evidence.old_features, evidence.screenshots,
        evidence.not_run, evidence.person_mac, evidence.other_rules,
    ]
    has_ui = any(change.edited and UI_CODE.match(change.path) for change in changes)
    return {f"H{number:02}": judge for number, judge in enumerate(judges)}, has_ui


def not_applicable(identifier, handback, has_ui):
    """The row of an N/A answer, or None when the rule has to be judged."""
    answered = identifier in handback.answers
    reason = handback.not_applicable(identifier if answered or identifier not in UI_IDS else "UI")
    if reason is None:
        return None
    if identifier in UI_IDS and has_ui:
        return refuse("N/A", "answered N/A, but the branch changes UI code")
    if identifier not in REASON_ALLOWED | UI_IDS:
        return refuse("N/A", "this id cannot be N/A")
    return Row(reason=reason) if reason else refuse("N/A", "N/A without a reason")


def judge_all(rules, has_ui, brief, handback):
    """(id, row) of every id, and the accepted exceptions. A rule that breaks is a FAIL."""
    judged, accepted = [], []
    for identifier, rule in rules.items():
        try:
            row = not_applicable(identifier, handback, has_ui) or rule()
        except (RuntimeError, OSError, ValueError, KeyError, IndexError) as error:
            row = refuse("error", f"cannot be judged: {error}")
        if identifier in handback.repeated:
            row.findings.append(refuse("answer", "answered twice").findings[0])
        exceptions = brief.accepted(identifier)
        accepted += [f"{identifier} {finding.text}: {exceptions[finding.key]}"
                     for finding in row.findings if finding.key in exceptions]
        row.findings = [finding for finding in row.findings if finding.key not in exceptions]
        judged.append((identifier, row))
    return judged, accepted


def report(judged, accepted):
    lines = []
    for identifier, row in judged:
        texts = [finding.text for finding in row.findings] or [row.reason or row.note]
        lines.append(f"{row.status():<4}  {identifier}  {texts[0]}")
        lines += [" " * 11 + text for text in texts[1:]]
    sections = {
        "Old debt in changed files, not judged:": [f"{name} {item.text}" for name, row in judged for item in row.debt],
        "N/A, for the Supervisor to accept:": [
            f"{name} {row.reason}" for name, row in judged if row.status() == NOT_APPLICABLE],
        "Exceptions the brief accepts:": accepted,
    }
    for title, items in sections.items():
        lines += ["", title, *(f"  {item}" for item in items)] if items else []
    failed = [identifier for identifier, row in judged if row.status() == FAIL]
    verdict = f"REFUSED: {len(failed)} of {len(judged)} FAIL ({' '.join(failed)})" if failed else "ACCEPTED: no FAIL"
    return lines + ["", f"verdict: {verdict}"], 1 if failed else 0


def documents(brief, handback, repo, commit):  # H00
    tips = handback.all("Tip")
    if not brief.exists or not handback.exists:
        return refuse("documents", "BRIEF.md or HANDBACK.md is missing in the task folder")
    if len(tips) != 1 or len(tips[0]) < 7 or repo.commit(tips[0].strip("`")) != commit:
        return refuse("documents", f"HANDBACK.md has no `Tip: {commit[:8]}`: it is not about this commit")
    return Row("BRIEF.md and HANDBACK.md, about this commit")


def record_of(repo, commit):
    return repo.build / "handover-results" / f"{commit}.txt"


def write_record(repo, commit, base, work, status, lines):
    record = record_of(repo, commit)
    partial = record.with_suffix(".tmp")
    record.parent.mkdir(parents=True, exist_ok=True)
    date = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    header = [f"sha: {commit}", f"base: {base}", f"work: {work}", f"date: {date}", f"exit: {status}", "rows:"]
    partial.write_text("\n".join(header + lines) + "\n")
    partial.replace(record)
    return record


def main():
    parser = argparse.ArgumentParser(prog="handover-check", allow_abbrev=False)
    parser.add_argument("ref", help="branch or commit that is handed over")
    parser.add_argument("--work", required=True, help="task folder with BRIEF.md and HANDBACK.md")
    parser.add_argument("--base", default="main", help="what the task must contain (default: main)")
    options = parser.parse_args()
    repo = Repository(Path.cwd())
    commit, base, work = repo.commit(options.ref), repo.commit(options.base), Path(options.work).resolve()
    if not commit or not base or not work.is_dir():
        parser.error("no such commit, base or task folder")
    brief, handback = Brief(work / "BRIEF.md"), Document(work / "HANDBACK.md")
    record_of(repo, commit).unlink(missing_ok=True)  # a check that breaks must not leave an older pass behind
    rules, has_ui = rules_of(repo, base, commit, brief, handback, work)
    judged, accepted = judge_all(rules, has_ui, brief, handback)
    lines, status = report(judged, accepted)
    print("\n".join(lines))
    print(f"record: {write_record(repo, commit, base, work, status, lines)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
