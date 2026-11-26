# Step 50 X3b: drop and paste of files, image paste, terminal identity (Peer choices)
- **Date:** 2026-11-16
- **Author:** Peer choices

- **Escaping.** Dropped and pasted paths are typed as Terminal and iTerm2 type them: a backslash before each ASCII
  character other than letters, digits and `/ . _ - + , : @ %`; non-ASCII as is (file URLs give decomposed, NFD,
  paths, typed unchanged); a path with a control character in single quotes. Reason: the familiar form, which Claude
  Code recognises for dropped images; a backslash-newline would join lines.
- **Precedence.** ⌘V takes file URLs before text (Finder's ⌘C adds the file name as text), text before an image. A
  drop takes file URLs, then text; text dragged from inside Kite counts only from a text view, so a project rail
  tile (private plain text) types nothing.
- **Switch off.** With "⌘V pastes images into AI agents" off, an image-only ⌘V does nothing (the old behaviour), no
  hint. A drop does not activate Kite; it only makes the terminal the window's first responder.
- **Strip list.** Besides the decided `TERM_PROGRAM*`, `LC_TERMINAL*`, `ITERM_*`, `KITTY_*`, `WEZTERM_*`, the list
  also removes `ALACRITTY_*`, `GHOSTTY_*`, `VSCODE_*`, `KONSOLE_*`, `ZELLIJ*`, `TERM_SESSION_ID`, `WT_SESSION`,
  `WT_PROFILE_ID`, `TERMINAL_EMULATOR`, `VTE_VERSION`, `COLORFGBG` (a wrong light/dark hint for the agents),
  `WINDOWID`, and `TMUX`, `TMUX_PANE`, `STY` (a Kite tab is not inside the multiplexer Kite was started from).
  `TERMINFO` is kept. Codex is detected by a `codex` path component (`TerminalForegroundActivity.includesCodex`).
