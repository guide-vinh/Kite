# In Split layout the view that had the keyboard at quit has it after relaunch
- **Date:** 2026-12-14
- **Author:** Supervisor (PO full authority 2026-11-24, batch brief next0118); recorded by Lead NEXT0118

- **Context:** ADR 2026-12-11-other-pane-terminal-after-relaunch left open whether, in Split layout (terminals in the
  bottom panel), an editor pane that had the keyboard at quit keeps it at relaunch; today the shown panel terminal takes
  it. PANERESTORE (2026-12-11-keyboard-pane-after-relaunch) already restores the keyboard pane in Tabs layout.
- **Decision:** Same rule as PANERESTORE for Tabs: the view that had the keyboard at quit has it after relaunch. The panel
  terminal takes the keyboard at launch only when it had it at quit, or when no editor tab was focused. Spec
  05-ui-states, terminal Running row, is updated to say so, and live step panerestore/p3 asserts it. Implemented as item
  A6 of the 0.1.18 batch, after MENUBAR.
- **Alternatives considered:** Keeping "the panel terminal always takes the keyboard in Split": rejected, it differs from
  Tabs layout and loses where the user was typing.
- **Consequences:** The workspace record must carry whether the panel terminal or an editor pane had the keyboard (or an
  existing field must already tell). Cross-mode rows: Split and Tabs, split panes, relaunch and update relaunch.
  Implemented (Peer SPLITKEY): the project's terminal record (`TerminalTabsRecord`, still version 4) has an optional
  `editorHadKeyboard`, written with every record from the workspace's focus memory (its last owner was an editor tab:
  a file, a diff or an editor-area terminal). A missing key (no record, a record of an older build, Restore terminal
  tabs off) counts as "no editor tab had it": the panel terminal takes the keyboard as before. With the key true, in
  Split layout, the restored panel selection does not take the keyboard on its own as it is shown
  (`TerminalLaunchKeyboardHooks.heldTabID`) until the user selects a tab or a move claims the keyboard, and the
  workspace asks the editor's active tab to take it once the remembered editor tabs are back; when none came back, the
  hold ends and the focus fallback decides. Explicit requests (the Terminal tool window key, Maximize Terminal) are
  not held. Live steps: panerestore/p3 (editor keeps it), p4 (panel terminal keeps it).
