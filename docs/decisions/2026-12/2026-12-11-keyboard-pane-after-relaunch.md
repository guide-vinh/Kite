# The pane and tab that had the keyboard at quit keep it after a relaunch, in Tabs layout too
- **Date:** 2026-12-11
- **Author:** Peer PANERESTORE (PO full authority 2026-11-24, Supervisor brief panerestore); recorded by Peer PANERESTORE

- **Context:** CROSSMODE h11 (run 48717331244): Tabs layout, editor split, pic.png in the right pane with the keyboard;
  after quit + relaunch the window read "zsh — cm", the left pane's terminal had the keyboard. Root cause: the terminal
  restore (`TerminalTabsViewModel+Restore`, `rememberedTabs`) turned the panel's remembered selection into the shown
  editor-area terminal whenever the layout is Tabs, also when the record was written with every terminal already in the
  editor area and none of them active (a file had the keyboard). `WorkspaceViewModel+TerminalTabs.addToEditorStrip`
  then activated that terminal over the remembered active file, taking the active tab and the keyboard's pane.
  A second path has the same effect: a terminal shown in the pane without the keyboard takes the keyboard on its own
  as its view is shown (`TerminalHostContainerView.requestFocus`), and `paneTookFocus(tabID:)` then moves the pane.
- **Decision:** (1) The panel selection becomes the shown terminal in Tabs layout only when its record entry was a panel
  tab (a panel-era record: the layout switched to Tabs while the terminals were still remembered in the panel).
  (2) An editor-area terminal takes the keyboard on its own as it is shown only in the focused pane, or unsplit
  (`EditorTabsViewModel.mayTakeFocusOnShow(in:)`, passed by `WorkspaceMainView` to `EditorAreaTerminalsView`). A click
  into the other pane's terminal and explicit focus requests are unchanged.
- **Alternatives considered:** Remembering the focused pane separately in a new record field: the pane already follows
  the remembered active tab (`EditorTabsRecord.activeIndex`), so the extra field would duplicate it, and the override
  would still win. Re-focusing the remembered tab after the terminals came back: hides the steal instead of removing it,
  and a late self-focus could still win the race.
- **Consequences:** When a terminal was shown in the pane without the keyboard at quit, that pane may show another of
  its tabs after the relaunch (the record of the other pane's tab covers files and diffs only, F3); remembering a terminal as the other pane's tab is a
  separate follow-up. Live check: `scripts/live-check/audit3/steps/panerestore/`.
