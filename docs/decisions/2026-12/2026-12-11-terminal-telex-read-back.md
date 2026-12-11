# The terminal answers the system Telex's read-back with the text it sent; t04 attaches the view by a focus change
- **Date:** 2026-12-11
- **Author:** Peer TELEX2 (brief docs/slp/handoff/work/telex2/BRIEF.md, PO: "Vietnamese typing in the terminal must work like in Terminal.app"); recorded by Peer TELEX2

- **Context:** Apple's Vietnamese Telex left raw keys in Kite's terminal ("tieengs Vieetj"). The input method's own log
  (hosted run 48707237312, `log show --predicate 'process == "VIM_Extension"'`) shows two separate causes. (1) When the
  input method is attached to the terminal it handles every key ("Key Press", "Recomposing syllable") and reads the word
  before the insertion point ("Get attributed string for range"); the view answered nil, so no "Inserting text" followed
  and the key went through raw (rows D1, D3 of that run, main's code). (2) When the harness selects Telex from another
  process, the view that has the keys at that moment is not attached at all: no VIM_Extension line while typing, the
  process was spawned only when the editor was clicked later (runs 48713437198, 48713448317). Terminal.app behaves the
  same: its window that had the keys wrote "tieengs Vieetj", a new window opened after the switch wrote "tiếng Việt"
  (run 48722334622, telex2/d9).
- **Decision:** (1) Kite fix: `attributedSubstring(forProposedRange:actualRange:)` returns the text the view sent since
  the last non-text key (`TerminalTypedContext`, at most 64 UTF-16 units, forgotten on Return, arrows, control keys and
  paste), as commit 8c6e4243 first proposed; tests `GridTelexReadBackTests`. The later attempts (`attributedString()`,
  marked-text attributes, `characterIndex` at the caret, commits 64cc8589 and 2d62849a) are not taken: the probe's
  "kite" client, which has none of them but answers the read-back, was edited by Telex (run 48707237312 P-kite2, P-kite3).
  (2) Test fix: basics2/t04 T21 clicks the editor and then the terminal after selecting Telex, so the terminal's input
  context is activated after the switch, as for any view a person clicks after switching.
- **Alternatives considered:** Reactivating the input context in Kite on every keyboard-source change: not needed by a
  person's switch through the system menu or shortcut (the system attaches the focused view) and Terminal.app does not
  do it either. Keeping all three BASICS3 answers: they are not needed for Telex to edit, and TELEX31's build with all of them showed cause 2 in run 48713448317.
- **Consequences:** The read-back offers only what Kite typed; a word the shell printed or that was typed before an arrow
  key is not read back, so Telex starts a new word there. Other input methods that read back (OpenKey's own engine does
  not) get the same text.
