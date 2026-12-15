# Two buttons hide the terminal panel, and one click is enough
- **Date:** 2026-12-08
- **Author:** Supervisor (brief TERMHIDE, PO request); details marked (Peer) by the termhide Peer

- **Context:** The PO asked for a button to hide the terminal. Only the menu and the Terminal key could, and the key
  hides only while the terminal has the keyboard.
- **Decision:**
  - A toggle at the trailing end of the editor area's top row (`TerminalPanelToggleButton`), on while the panel shows;
    with split panes only in the right one. It comes after Info, so it does not move when Info appears (Peer).
  - Hide Terminal in the panel's header, right after Maximize (`TerminalHideButton`), also while maximized.
  - Neither in Tabs layout: there is no panel.
  - One click hides, whoever has the keyboard; the keyboard then goes to `focusFallback()`. From maximized, the layout
    is restored and the panel hidden. One click shows; the terminal then gets the keyboard, as with its key (Peer).
  - Like the Terminal key, a click first closes an open card (Peer).
  - In a strip too narrow for one tab of `Layout.editorTabMinWidth` beside "»" (split panes at the minimum window), the
    tabs get narrower instead, so the active one keeps its "×" in view (Peer).
  - The glyph of Hide is a chevron down (`chevron.down`; replaced the first arrow down to a line on 2026-12-15, see
    2026-12-15-hide-terminal-chevron.md).
  - The Terminal key keeps its behaviour, and the shown state stays app-wide (FR-LAY-08).
- **Alternatives considered:** A minus for Hide: next to "+" it reads as Remove Tab. Calling the key's toggle: the first
  click would only move the keyboard when the editor or Files has it.
- **Consequences:** The tooltips name the Terminal key, which still needs two presses to hide a panel without the
  keyboard. With no file open and the sidebar hidden, nothing is left to take the keyboard after a hide, as with the key.
