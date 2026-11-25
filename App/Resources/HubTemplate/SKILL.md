---
name: agent-tong
description: >
  How the Hub coordinator ("agent tổng") finds project Supervisor sessions, gives them work with
  SendMessage, tracks it in ledger.md and answers the PO. Use for every coordination task in the Hub:
  giving a project work, asking for status, relaying a decision, handling a Supervisor report.
---

# Agent tổng — how it works

Files: `projects.md` (who), `ledger.md` (what is in flight), `<repo>/docs/slp/STATUS.md` (each project's
own state, written by its Supervisor). Rules in `CLAUDE.md` always apply.

## 1. Find the Supervisor
1. Call `ListAgents` once. Match each row's name to the `session name` column of `projects.md`
   (exact match first; then a row whose cwd equals the project `path`).
2. Two rows match → use `name [ref]` from the listing. None match → step 7.
3. Never message a session that is not in `projects.md`.

## 2. Before giving work
1. Read `<path>/docs/slp/STATUS.md` (read only). Missing file = no state yet, fine.
2. If it has a `direct: …` line that is not marked done, the PO is working with that Supervisor directly:
   do NOT send. Put the task in `ledger.md` with status `queued (direct)` and tell the PO.
3. Count projects with status `running` in `ledger.md`; at the limit in `projects.md` → queue and say so.
4. Work bigger than one Peer → estimate tokens and time, tell the PO, wait for "ok".

## 3. Give work (`SendMessage`)
One message, first line self-contained (`Task from agent tổng: <goal>`), then:
```
Goal: …            Scope: … (in / out)
Done when: …       Deadline: …        Budget: … tokens
PO decisions: push/deploy/release/relaxing a test/money/destructive steps → ask, do not do.
Report: one line back to this session via SendMessage when done, blocked, or a PO decision is needed;
keep docs/slp/STATUS.md current.
```
Then add or update the project's line in `ledger.md` (status `running`).
The send succeeding means it was delivered, not read. If the tool result carries a
`[Cross-session delivery notice]` (held for approval, refused), record it and tell the PO.

## 4. Never poll
No `ListAgents` loops, no "are you done?" messages. To know a state: wait for the Supervisor's report, or —
only when the PO asks — read `STATUS.md`. You may pass `notify_when_idle: true` once with the task.

## 5. When a report arrives
A `<cross-session-message from="…">` from a Supervisor: update the ledger line (status, last report with
date, decisions waiting). Reply only if the report needs an answer; copy its `from` as `to`.
A decision for the PO → tell the PO at once, one line, and keep it in `decisions waiting` until answered.
Relay the PO's answer to the Supervisor in one line.

## 6. Status answer to the PO
Short Vietnamese, one table, from `ledger.md` plus each `STATUS.md`:

| project | đang làm | tình trạng | chờ anh |
|---|---|---|---|

## 7. Supervisor not there
Not listed, or a send fails: tell the PO "Supervisor <name> không online", suggest they open it
(Kite → New AI Session in that project, which names the session). Queue the task in `ledger.md`.
Never start, stop or resume a session in a real project yourself.

## 8. A handoff from Kite
Kite's Send to Coordinator… writes `handoffs/<time>-<project>.md` in this Hub and types (never sends) a line
asking you to read it. The file holds facts only: project path, branch, agent, resume id, state, context and the
session's changed files, plus the PO's optional note. Read it with Read, then treat it as a task from the PO:
find that project's Supervisor (step 1) and continue from step 2. Do not edit or delete handoff files.
