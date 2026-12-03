# A Chat transcript reached through a link out of the Claude config folder is never followed
- **Date:** 2026-12-03
- **Author:** Peer HYGIENE (PO full authority 2026-11-24, decided by the Peer per its brief); recorded by the Peer

- **Context:** PLAN-019 B HYGIENE: a transcript path that is a symlink leaving the Claude config folder must not be
  followed outside it. The Chat view reads one session's content (ADR 2026-12-02); a link at
  `projects/<folder>/<session>.jsonl`, or a linked `projects/<folder>`, could point it at any file the user can read.
- **Decision:** `ClaudeSessionLocator.transcriptFile` uses a transcript only when its path, every symbolic link
  resolved, lies inside its config folder resolved the same way (`ClaudeSessionLocator.staysInside`); otherwise it logs
  `claudeTranscript outsideConfigFolder` (new `AgentSessionFactsError` case) and the session is `transcriptMissing`, so
  Chat shows its missing-transcript state and the facts reader reads nothing. A config folder that is itself a link (kept
  with dotfiles) works. `ChatTranscriptFile` opens with `O_NOFOLLOW`, so a link put at the path after locating reads as
  `unreadable` (the failed state). Tests: `ClaudeSessionLocatorTests.aTranscriptLinkedOutOfTheConfigFolderIsNotUsed`,
  `aConfigFolderThatIsALinkStillFindsItsTranscript`, `ClaudeChatTranscriptTailTests.aTranscriptThatIsALinkIsNotFollowed`.
  `scripts/check-app-sources.py` gains `ChatContentLog`: a log call in the Chat sources interpolates only counts,
  durations and log labels.
- **Alternatives considered:** A new Chat state naming the link: rejected for now (strings in two languages and a view
  for a case Claude Code never creates); the missing-transcript state plus the log label is enough. Refusing only a
  final-component link: rejected, a linked project folder leads out the same way.
- **Consequences:** A user who moved `~/.claude/projects` elsewhere and linked it back loses Chat for those sessions;
  linking the whole config folder instead works.
