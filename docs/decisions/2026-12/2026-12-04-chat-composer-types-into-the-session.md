# The Chat composer types into the tab's own terminal session
- **Date:** 2026-12-04
- **Author:** PO request 2026-12-04 (brief CHATSEND); recorded by Peer CHATSEND

- **Context:** The Chat view (CHATVIEW, ADR 2026-12-02 chat-view-reads-one-sessions-content) was read-only. The PO
  asked to work with the Claude Code session from the Chat view without switching back to the terminal. CLAUDE.md §6
  forbids network calls, so the Chat cannot talk to Claude itself.
- **Decision:**
  - A composer sits at the bottom of each open Chat (`ChatComposerView`, `ChatComposerEditor`,
    `ChatComposerViewModel`, owned by `TerminalChatViewModel` per tab, made and dropped with the Chat). ↩ and ⌘↩ send,
    ⇧↩ / ⌥↩ add a line, the field grows to `Limits.chatComposerMaxLines` lines and then scrolls; while an input method
    composes, every key is the input method's. Opening the Chat gives the composer the keyboard.
  - Sending writes into the tab's own PTY, the one Claude Code reads, through the terminal's existing typing path:
    `TerminalSession.insert(text:)` (a paste, bracketed because Claude Code sets mode 2004; `PasteEncoder` removes ESC
    and other controls, so a message cannot end the paste early), then, after `Timing.chatComposerReturnDelay`, one
    Return through the new `TerminalSession.press(_:)` (`TerminalSessionKey`: CR or ESC). Both go through
    `TerminalTabsViewModel+ClaudePrompt`, which types only once the foreground probe sees Claude Code in that tab; Send
    to Coordinator… (`typeCoordinatorPointer`) now uses the same probe. Kite never calls the Claude API.
  - The message is not added to the list: it shows when the transcript does. Until a newer prompt appears (or
    `Timing.chatComposerSendingTimeout`, for a prompt Claude Code queues while it works) the composer says "Sending…".
  - Stop (shown while the facts say `working`, ⌘.) presses Esc in the session. Esc in the composer does nothing.
  - "Claude is waiting for a choice in the terminal" shows while the pid file's status is `waiting` (any
    `waitingFor`: permission prompt, input needed, dialog, other), read by the Chat's existing facts poll; sending is
    off then, and the notice's button shows the terminal and gives it the keyboard. No other signal is used.
  - Privacy: the composer's text is never logged or stored; the draft lives in memory while the Chat is open and is
    dropped when it closes. Images pasted or dropped into the composer are not supported (out of scope).
  - Codex and custom sessions still have no Chat, so no composer.
- **Alternatives considered:** (a) type the message as keystrokes (`typeLine`): a multi-line message would be submitted
  line by line, rejected; (b) a second "type into a terminal" path for the Chat: the brief forbids a parallel path, and
  the coordinator's probe already guards against typing at a shell prompt, so it was shared instead; (c) answer
  permission prompts from the Chat: the TUI's menu cannot be driven reliably from outside, so the notice sends the user
  to the terminal; (d) an optimistic row for the sent message: it would duplicate the transcript's row, rejected.
- **Consequences:** The Return is pressed only if Claude Code still runs after the pause; if it quit in between, the
  pasted text stays at the prompt unsent and the composer shows the error with the draft restored. The composer pastes
  only while the program has bracketed paste on (`TerminalSession.isBracketedPasteOn`, `pasteToSubmit`): without it a
  multi-line paste asks first (Q11) and the Return would arrive before the text (seen in the live check against a stub
  without mode 2004), so nothing is typed and "the terminal isn't taking pasted text" shows. Claude Code sets the mode
  at its prompt. The waiting signal is as fresh as the facts poll (`Timing.chatFactsPollInterval`).
