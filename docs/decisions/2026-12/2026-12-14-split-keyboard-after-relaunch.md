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
