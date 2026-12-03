# A restored editor-area terminal is shown, and the editor strip has its own Chat toggle
- **Date:** 2026-12-03
- **Author:** Peer fix018a (Supervisor brief after live check LIVE018); recorded by the Peer

- **Context:** LIVE018 on integration head ae5dc679 (TERMTAB, ADR 2026-12-03-terminal-tabs-in-the-editor-area):
  after a relaunch the editor strip showed the restored terminal's chip but the editor area said "No file open";
  a Claude Code terminal in the top strip had no Chat toggle where it lives (the panel's toggle acts on the panel's
  selected tab, a shell, so it was off).
- **Decision:** Restored editor-area terminals were appended to the strip and never activated, and the editor record
  never remembers a terminal as active. Now `TerminalTabRecord.isEditorAreaActive` (optional, written only `true`,
  within record version 4) remembers the editor area's active terminal (written when it changes,
  `TerminalTabsViewModel.editorAreaActivated`); `onEditorAreaTabsAdded` passes `EditorAreaTerminalEntry`
  (`.opened` / `.restored(active:)`), and `WorkspaceViewModel+TerminalTabs` activates the remembered terminal after
  the editor's own restore, else the first restored terminal when no tab is active; the keyboard is not taken. The
  editor tab band shows `ChatToggleControl(chat:tabID:)` at its trailing end while the active tab is a terminal; the
  control now takes the tab it acts on (the panel passes its selected tab). ⌃⌘C keeps acting on the acting terminal.
- **Alternatives considered:** Always activate the last restored terminal (would hide a file that was active at
  quit); remember terminals in the editor record (the editor record stays file-only, ADR 0039 pattern); a Chat item
  in the chip's context menu only (not visible, the brief asks for a visible toggle).
- **Consequences:** Older builds ignore the new key. The live-check harness now raises and captures the copy's
  project window before a TT check's cleanup (`CheckContext.resultScreenshot`), and TT.restore also requires that the
  editor area does not show "No file open".
