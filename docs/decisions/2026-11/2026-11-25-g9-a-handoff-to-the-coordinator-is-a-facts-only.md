# G9: a handoff to the coordinator is a facts-only file in `<hub>/handoffs/`, pointed to by a typed line that Kite never sends (G9 Peer; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G9 Peer; Supervisor, PO full authority 2026-11-24

- *Context:* G9 lets the user pass an agent tab's work to the coordinator (agent tổng, step 52) without copy and paste:
  from a terminal tab's context menu, a sessions board row (G3) and a command. Writing into another session's prompt
  must be an explicit click, shown first. The coordinator runs Claude Code in the hub folder, reads with Read (Bash is
  denied there) and already has the hub on its path.
- *Decision:*
  - **Format and place.** One Markdown file per handoff, `<hub>/handoffs/<yyyyMMdd'T'HHmmss'Z'>-<slug>[-n].md`: UTC
    time first so names sort by when they were written; an ASCII slug of the project folder (accents folded, `đ` as
    `d`, at most 40 characters, `session` when nothing is left); `-2`, `-3` … up to 50 for the same second. Fixed
    English field names (a format the agent reads, like the typed `claude` line; not UI text): Created, Project,
    Branch, Agent, Resume id (only a UUID), State, Waiting for, Context; then "Changed files in this session" (G2's
    baseline, capped at 200, every path a JSON string) and the user's note. Nothing else: no terminal output, message
    text, environment variables or file contents.
  - **Never overwrite.** The free name is picked when the sheet opens (so the sheet shows the exact file and line) and
    written with `.withoutOverwriting`; a file (or dangling link) that appeared meanwhile is left alone and the banner
    says so, with nothing typed.
  - **Type, do not send.** On "Save and Type Line" Kite writes the file, opens or focuses the coordinator through
    Window → Coordinator's path (its tool check and shell-ready typing of `claude`), waits up to 30 s
    (`Timing.hubHandoffAgentWait`) for Claude Code in the coordinator tab's foreground, then pastes one line,
    `Read the handoff file <ShellWord path> and take over that task.` (EN or VI by the app's language), with no Return.
    The user reads it in the hub tab and sends it. Not typed in time: the file stays, the banner names it.
  - The hub is the stored `AppSettings.aiCoordinatorFolder` when it is the hub or may become one; none stored (the
    coordinator was never opened and none chosen) disables the command with a reason that points to Settings.
  - The hub template's skill gains a short "A handoff from Kite" section (new hubs only; existing hubs keep theirs).
- *Alternatives considered:*
  - Send the line with Return. Rejected: the brief's rule; another session's prompt changes only on the user's own
    Return, after reading it there.
  - Put the facts in the typed line itself. Rejected: long, multi-line text in a prompt; a file can be re-read later,
    and the line stays short and checkable.
  - Start `claude "<prompt>"` in a new hub tab. Rejected: it submits the prompt at once.
  - JSON instead of Markdown. Rejected: the coordinator and the PO both read it; Markdown with JSON-quoted paths is
    unambiguous enough and readable.
  - Localized field names. Rejected: the file is a format for an agent; only the note is the user's language.
  - Use the default hub (`Documents/Kite Hub`) when none is stored. Rejected: writing into a folder the user never
    chose or opened; the reason names Window → Coordinator, which sets it up once.
- *Consequences:*
  - The command needs a running agent in the tab (the board's row gives its state); a tab whose agent has quit is
    not offered.
  - Handoff files accumulate in the hub; Kite never deletes them (the coordinator is told not to either).
  - A coordinator that is busy gets the line pasted into its input box, behind what it is doing; one that never starts
    gets nothing typed.
  - Spec FR-TERM-98 (Partially until a live round trip with a real hub) and FR-TERM-99.
