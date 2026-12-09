# Closing a terminal asks also when its shell runs a background or waited-for job
- **Date:** 2026-12-09
- **Author:** FIXBASICS Peer, under the Supervisor's brief (PO full authority 2026-11-24); recorded by the Peer

- **Context:** BASICS2 bug 2: `sleep 300 & wait` (or `sleep 300 &`) and then ⌘W, the red button or ⌘Q ended the job
  without a question: only the pty's foreground group counted, and there the shell's own group is in front.
- **Decision:** `ShellJobReporting.closingActivity()` (CoreKit; `KiteTerminalSession`) answers the foreground job,
  else the shell's child processes (`LibprocForegroundProcessInspector.shellJobs`, `proc_listpids` by parent).
  `TerminalTabsViewModel.busyTabs` and `updateBusyTabs` use it, so tab close, window close, project close, quit
  and the update relaunch all ask, as Terminal.app does. `foregroundActivity` keeps its meaning for the agent line,
  the Run panel and image paste.
- **Alternatives considered:** Changing `foregroundActivity` itself: it also decides whether an agent is idle at its
  prompt and whether the Run panel may type; a background job would have looked like a busy prompt there.
- **Consequences:** A shell plugin that keeps a child running at the prompt (for example a prompt daemon) also asks,
  as in Terminal.app. Only direct children of the shell count; a job's own children are named through it.
