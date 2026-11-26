# Settings: the tab bar sits below the title bar (PO report on 0.1.1)
- **Date:** 2026-11-19
- **Author:** PO report on 0.1.1

- **The Settings tab chips are a 52 pt row right below the 32 pt title bar, no longer in it beside the traffic
  lights.** Only the glass shell runs under the transparent title bar. The window grows by the title bar (32 pt:
  572 / 632 / 722 / 826 for Small … Extra Large, `settingsWindowHeight(at:)`), so the content below it keeps the old
  window heights (`settingsContentHeight`) and the pane keeps its size. Reason: on macOS 27
  the title bar draws over content placed under it; the PO saw the glyphs hidden at the traffic lights' height and
  the selected chip only around the label. `SettingsWindowTitlebarTests` checks the app's own Settings window.
