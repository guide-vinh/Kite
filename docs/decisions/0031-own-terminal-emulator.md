# 0031 — Kite's own terminal emulator (PTY + VT parser + screen + AppKit renderer), replacing SwiftTerm
- **Status:** Proposed
- **Date:** 2026-11-04

Labels used in this ADR: **[yêu cầu]** = a requirement from the user, CLAUDE.md or an earlier accepted decision;
**[lựa chọn thiết kế]** = a design choice made here, with its reason; **[chưa rõ]** = not decided, listed as a
question in [`../slp/briefs/T0-own-terminal-plan.md`](../slp/briefs/T0-own-terminal-plan.md) ("Questions for the user").

Numbering: 0030 is left free for the step-25 keymap ADR, which is still `0029-keymap-presets.md` on its branch and
must be renumbered when it merges (STATE "HANDOFF 2026-11-03").

## Context
- **User decision 2026-11-04** ([DECISIONS](../DECISIONS.md#2026-11-04--user-decision-replace-swiftterm-with-kites-own-terminal)):
  Kite writes its own terminal with no third-party code, to remove the supply-chain risk. SwiftTerm stays behind a
  switch until the own terminal runs Claude Code, vim, htop, less, the git pager and fzf well; then SwiftTerm and its
  pin are removed. [yêu cầu]
- **What SwiftTerm costs today** (facts in that DECISIONS entry and [0002](0002-swiftterm-pinned-by-commit.md)):
  ~41k lines in 77 files at pin `464df52`; it resolves `swift-argument-parser` and declares `swift-docc-plugin`; it
  runs a build-tool plugin, so every build passes `-skipPackagePluginValidation`; it compiles a Metal shader, so
  contributors need the 840 MB Metal Toolchain; `make audit` needs the network.
- **What we already had to patch around** (all on main, see the ADRs and step-10 brief):
  - OSC 52 clipboard read and write wired to `NSPasteboard.general` with no user action; we intercept it with
    `TerminalDelegateProxy` ([0013](0013-terminal-escape-sequence-security.md)).
  - Title reports answer with fixed empty strings because SwiftTerm's `send` could not be filtered (0013).
  - IME: an attributed `insertText` was silently dropped and `replacementRange` ignored (Press-and-Hold "a"→"aâ");
    fixed in `KiteTerminalView` (`Packages/TerminalKit/Sources/TerminalKit/KiteTerminalView.swift`,
    `TextInputReplacement.swift`). Vietnamese typing with OpenKey/Telex was confirmed live after that fix
    (DECISIONS 2026-10-30).
  - The symbol font cascade (`✻` U+273B, `⎿` U+23BF used by Claude Code) only reaches regular weight, because
    SwiftTerm's `FontSet` is internal (`TerminalFontResolver.swift`).
- **The seam already exists.** The app talks only to CoreKit's `TerminalSession` / `TerminalSessionProvider`
  (`Packages/CoreKit/Sources/CoreKit/TerminalSession.swift`, `TerminalSessionProvider.swift`); `view` is `AnyObject`
  ([0012](0012-terminal-session-view-anyobject.md)). Lifecycle, reaping and the close-confirm probe
  (`tcgetpgrp` via `LibprocForegroundProcessInspector`) are in [0018](0018-terminal-session-lifecycle.md); the child
  environment in [0020](0020-terminal-environment.md). App code that touches SwiftTerm directly: none in `App/`;
  in tests only `AppTests/Support/SampleTerminalOutput.swift` (`import SwiftTerm`, `feed(text:)` for snapshots).
- **Rules that shape the design:** CLAUDE.md §2 (Swift 6, strict concurrency, AppKit for the terminal view, kits
  depend only on CoreKit), §3 (protocols in CoreKit, DI, no singletons, never block main, ≤300 lines/file,
  ≤40 lines/function), §4 (no hardcoded paths, named constants, localized strings, font from Settings,
  `ShortcutRegistry`), §6 (typed errors, no force unwraps, no network, never log terminal content), §7 (performance),
  §8 (Swift Testing, no machine-state dependence). [yêu cầu]
- CLAUDE.md §2 still names SwiftTerm as the only allowed third-party dependency and describes TerminalKit as
  "wraps SwiftTerm". Changing that text needs the user's approval (§2, §9.4). [yêu cầu]

## Decision

### D1. Module layout
- **New target `TerminalCore` inside the existing `Packages/TerminalKit` package** (a package-level target, not a
  new kit, so the "kits depend only on CoreKit" rule is untouched). [lựa chọn thiết kế]
  - Imports Foundation only (no AppKit, no Darwin I/O, no CoreKit). Pure value types and pure functions:
    UTF-8 decoder, VT parser, screen model, scrollback, mode state, reply builder, key and mouse encoders over a
    platform-neutral event model, selection model, search, sanitizers, Unicode width.
  - 100 % unit-testable without a window or a process; fuzzed in tests.
- **`TerminalKit` target** keeps everything platform-bound: PTY + process spawn, the reader thread, the AppKit view
  and CoreText renderer, `NSTextInputClient`, pasteboard, link opening, accessibility, the session and its provider.
  It depends on `TerminalCore` and `CoreKit` (and SwiftTerm, until the removal step).
- **Test targets:** `TerminalCoreTests` (pure, fast, fuzz, fixture replay) and the existing `TerminalKitTests`.
- **Names** (new types never reuse SwiftTerm-era names): `PTYTerminalSession: TerminalSession`,
  `PTYTerminalSessionProvider: TerminalSessionProvider`, `TerminalGridView: NSView`, `PseudoTerminal` (PTY + child),
  `TerminalEngine` (lock-guarded core state). Shared pieces stay and are reused as is: `TerminalEnvironmentBuilder`,
  `ChildProcessReaper`, `WaitStatus`, `LibprocForegroundProcessInspector`, `TextInputReplacement`,
  `TerminalFontResolver` (extended to all weights), `ClipboardWritePolicy`. [lựa chọn thiết kế]
- **CoreKit protocols do not change**, so the app changes only in `AppEnvironment` (which provider), Settings (the
  switch) and Settings UI. Additions to CoreKit are allowed only if a parity item needs them (e.g. a `find` entry
  point); each needs its own review. [lựa chọn thiết kế]

### D2. PTY and process layer (TerminalKit)

> **Update 2026-11-05 (T2 round A, Supervisor):** spawn method decided — our own small C target `PTYSpawnSupport` (`kite_pty_spawn`: fork; child does setsid, TIOCSCTTY, dup2 0/1/2, closes other fds, resets signals, chdir, execve; errors via a close-on-exec pipe). `posix_spawn` with SETSID did not give the child a controlling terminal on macOS 27 (`tcgetpgrp` 0, Ctrl-C ignored). Concurrent `posix_openpt` calls can fail with a kernel-internal errno (-6); `kite_pty_open_master` serialises them behind one process-wide `pthread_mutex` and maps non-positive errno to `EAGAIN`. **Approved exception (user, 2026-11-05)** to CLAUDE.md §3 "no global mutable state": this one data-free mutex. SwiftTerm's `forkpty` is outside the lock, so while both engines exist T10 must retry once on EAGAIN; the risk ends at T20.
- **Open the PTY with Darwin:** `posix_openpt(O_RDWR | O_NOCTTY | O_CLOEXEC)`, `grantpt`, `unlockpt`, `ptsname_r`. [yêu cầu]
- **Spawn the child with `posix_spawn`**, not `fork` from Swift: after `fork` in a multithreaded process only
  async-signal-safe calls are allowed, and Swift code may allocate or retain. [lựa chọn thiết kế]
  - Attributes: `POSIX_SPAWN_SETSID` (new session), `POSIX_SPAWN_CLOEXEC_DEFAULT` (only the slave reaches the child),
    `POSIX_SPAWN_SETSIGDEF` + `POSIX_SPAWN_SETSIGMASK` (default handlers, empty mask, so SIGINT/SIGPIPE behave),
    file actions: open the slave on fds 0/1/2, `chdir` to the project root (`posix_spawn_file_actions_addchdir_np`).
  - **[chưa rõ] Controlling terminal:** the slave must become the child's controlling terminal (job control,
    Ctrl-C, `tcgetpgrp` for the close-confirm). Whether opening the slave after `setsid` inside `posix_spawn`
    acquires it on macOS is to be **proved by the T2 spike (round A)** (test: child's `tcgetpgrp(0) == getpgrp()`, Ctrl-C reaches
    a foreground `sleep`). Fallbacks, in order: (a) a tiny C target in the package written by us
    (`fork`, `setsid`, `ioctl(TIOCSCTTY)`, `dup2`, `execve`, `_exit` only); (b) Darwin `forkpty` with all argv/envp
    C buffers prepared before the fork and only `execve`/`_exit` after it. (a) needs the Supervisor's approval
    (non-Swift code); question Q7.
- **Login shell and environment** reuse what exists: `ShellEnvironment` (captured once by ProcessKit, passed in
  `TerminalConfiguration`), `TerminalEnvironmentBuilder` (`TERM=xterm-256color`, `COLORTERM=truecolor`, `LANG`
  rule), argv[0] `"-" + shell name` ([0020](0020-terminal-environment.md)). No `/bin/sh` fallback. [yêu cầu]
- **termios defaults** set on the slave before spawn: canonical mode with echo, `IUTF8` (so Backspace in a line
  editor erases a whole UTF-8 character; matters for Vietnamese), `VERASE = DEL`, standard control chars.
  [lựa chọn thiết kế]
- **Size:** `TIOCSWINSZ` on the master with rows, cols and pixel size before spawn and on every grid change (the
  kernel sends SIGWINCH to the foreground group). Resize is debounced by `TerminalKitTiming.resizeDebounce` only for
  live window drags; the final size is always sent. [yêu cầu]
- **Read loop off the main thread:** one dedicated reader thread per session does blocking `read(master, buf,
  Limits.readChunk)` (64 KiB) and feeds the bytes to the engine under its lock, in slices of at most
  `Limits.parseSlice` (16 KiB) so the main thread never waits more than one slice. [yêu cầu + lựa chọn thiết kế]
  - Why a thread and a lock, not an actor: the thread gives natural **backpressure** (it does not read again until
    the slice is parsed, so the kernel's PTY buffer fills and the writing program blocks); the renderer takes a
    snapshot synchronously under the same lock at most once per display frame. `TerminalEngine` is a `Sendable`
    final class whose state is only touched inside `OSAllocatedUnfairLock.withLock` (no `@unchecked Sendable`).
    The public session API stays `@MainActor` + `async` as CoreKit defines it (CLAUDE.md §3). [lựa chọn thiết kế]
- **Writes** (keys, paste, terminal replies) go through one `PTYWriter`: master in `O_NONBLOCK`, a FIFO of pending
  bytes, a `DispatchSourceWrite` when `EAGAIN`; the queue is capped (`Limits.maxPendingInput`, 1 MiB) and a paste
  beyond it is refused with a visible error. Never blocks the main thread. [lựa chọn thiết kế]
- **Exit:** a `DispatchSource` process source (`.exit`) plus `EIO`/EOF on the master end the reader; the PID goes to
  `ChildProcessReaper` exactly as today ([0018](0018-terminal-session-lifecycle.md)); `onExit` fires once.
  `foregroundActivity()` duplicates the master (`F_DUPFD_CLOEXEC`) and calls the existing inspector. [yêu cầu]

### D3. Parser (TerminalCore)
- **A VT500-style state machine** following the published DEC/ANSI parser state diagram (states ground, escape,
  escape-intermediate, CSI entry/param/intermediate/ignore, DCS entry/param/intermediate/passthrough/ignore,
  OSC string, SOS/PM/APC string). Written from the public description; no emulator code is read for it. [yêu cầu]
- **Input is bytes; UTF-8 is decoded in the ground state** by our own decoder that keeps partial sequences across
  reads, maps invalid, overlong and surrogate encodings to U+FFFD, and never consumes a following ESC or C0 as part
  of a broken sequence. [yêu cầu]
- **C0** executed anywhere (except inside strings, where CAN/SUB abort and ESC starts ST). **C1** recognised in
  their 7-bit form (`ESC @`…`ESC _`); decoded code points U+0080–U+009F are dropped, never executed (they would
  otherwise turn UTF-8 text into controls). [lựa chọn thiết kế]
- **Output is a list of typed actions** (`print(scalars)`, `execute(c0)`, `csi(params, intermediates, final)`,
  `esc(intermediates, final)`, `osc(command, payload)`, `dcs(...)`); the screen applies them. Parameters support
  sub-parameters (`:`), needed for `38:2::r:g:b` and `4:3` (curly underline). [yêu cầu]
- **Limits** (all in `TerminalLimits`, CLAUDE.md §4): ≤ 32 parameters, each clamped to 65 535; ≤ 4 intermediates;
  OSC payload ≤ 4 KiB (OSC 8 URI ≤ 2 KiB); DCS payload ≤ 4 KiB then ignored to its end; an over-limit sequence is
  dropped whole and the parser returns to ground. [yêu cầu: limits on sequence length]

### D4. Screen model (TerminalCore)
- **Grid of cells**; a cell holds the base scalar (or an index into a per-row cluster table for base + combining
  marks / ZWJ sequences, capped at `TerminalLimits.maxScalarsPerCell` = 8), a width marker (1, 2 = wide head,
  0 = wide tail), a style id (interned foreground, background, underline colour, flags) and a hyperlink id.
  Target ≤ 16 bytes per cell. [lựa chọn thiết kế]
- **Unicode width:** our own table: East Asian Wide/Fullwidth = 2, emoji with default emoji presentation = 2,
  nonspacing/enclosing marks and format characters = 0, everything else 1; ambiguous = 1; VS16 does not widen
  (mode 2027 is not offered). This matches what Node's string-width (Claude Code) and ncurses assume.
  **[chưa rõ] Source of the width data** (Q6): Swift's `Unicode.Scalar.Properties` has no East Asian Width; options
  are a generated table checked in from Unicode's data files (one-time download, needs approval) or ranges derived
  from Swift properties plus the CJK/Hangul/fullwidth blocks.
- **Combining characters** (NFD Vietnamese `e` + U+0302 + U+0301) join the previous cell; a mark at column 0 of an
  empty row is placed in a cell of its own. [yêu cầu]
- **Normal and alternate screens**; the alternate screen has no scrollback; 47 / 1047 / 1048 / 1049 semantics as
  xterm. [yêu cầu]
- **Scrollback:** a ring buffer of rows, trailing blank cells trimmed, rows store style runs instead of per-cell
  styles. Capped by lines (`terminal.scrollbackLines`, default **[chưa rõ] Q1**, suggested 10 000) **and** by bytes
  (`TerminalLimits.maxScrollbackBytes`, suggested 64 MiB per session); the oldest rows are dropped first.
  ED 3 (`CSI 3 J`) clears it. [yêu cầu: scrollback memory limit]
- Scroll regions (DECSTBM), origin mode (DECOM), autowrap (DECAWM) with the pending-wrap ("last column") flag,
  insert mode (IRM), tab stops (HTS, TBC, default every 8), cursor save/restore (DECSC/DECRC, also saves charset,
  origin mode and style), DEC Special Graphics charset via G0/G1 + SI/SO (ncurses line drawing), reverse video
  (DECSCNM). Left/right margins (DECLRMM, mode 69) are not supported. [yêu cầu + lựa chọn thiết kế]
- **Resize reflow:** soft-wrapped lines are rewrapped on width change in the normal screen and scrollback (what
  SwiftTerm and Terminal.app do; Claude Code's output lives in the normal screen). The alternate screen is cropped
  or padded, not reflowed. Reflow is its own step (T13). [lựa chọn thiết kế; Q12]
- **Dirty tracking:** every mutation marks rows dirty; a scroll is recorded as a scroll delta so the renderer can
  shift rather than redraw. [lựa chọn thiết kế]

### D5. Supported sequences (summary; full table in [the spec](../spec/terminal-emulator.md#supported-sequences-te-seq))
Chosen from what the target programs use: Claude Code (Ink-based TUI in the normal screen, truecolor, bracketed
paste, focus events, synchronized output, possibly the kitty keyboard protocol), vim, htop, less / git pager, fzf.
- **C0:** BEL, BS, HT, LF, VT, FF, CR, SO, SI, CAN, SUB, ESC; ENQ answers nothing. [yêu cầu]
- **ESC:** IND, NEL, HTS, RI, DECSC, DECRC, RIS, DECKPAM/DECKPNM, DECALN (`ESC # 8`), charset designation
  `ESC ( 0 | B` and `ESC ) 0 | B`, ST. [yêu cầu]
- **CSI:** ICH, CUU, CUD, CUF, CUB, CNL, CPL, CHA, CUP, CHT, ED (0–3), EL, IL, DL, DCH, SU, SD, ECH, CBT, HPA, HPR,
  REP (capped to the screen size), DA1, DA2, VPA, VPR, HVP, TBC, SM/RM, DECSET/DECRST, SGR, DSR 5/6 and DECXCPR,
  DECSTBM, SCOSC/SCORC, DECSCUSR (cursor styles 0–6), DECSTR, DECRQM (ANSI and DEC), XTVERSION, XTWINOPS 22/23
  (title stack) only. [yêu cầu + lựa chọn thiết kế]
- **SGR:** 0, 1, 2, 3, 4 and 4:0–4:5 (none/single/double/curly/dotted/dashed), 5/6 (rendered steady, not blinking),
  7, 8, 9, 21, 22–29, 30–37, 38;5;n, 38;2;r;g;b and the colon forms, 39, 40–47, 48 (same forms), 49, 53/55,
  58/59 (underline colour), 90–97, 100–107. 256 colours: the 16 from the theme, the 6×6×6 cube and 24 greys by the
  standard xterm formula. Truecolor stored as is. [yêu cầu]
- **DEC private modes:** 1 DECCKM, 5 DECSCNM, 6 DECOM, 7 DECAWM, 12 cursor blink, 25 DECTCEM, 47/1047/1048/1049,
  1000/1002/1003 mouse, 1006 SGR mouse encoding, 1004 focus events, 1007 alternate scroll, 2004 bracketed paste,
  2026 synchronized output; ANSI 4 IRM, 20 LNM. Unknown modes answer "not recognised" to DECRQM. [yêu cầu]
- **Kitty keyboard protocol** (`CSI ? u`, `CSI > u`, `CSI < u`, `CSI = u`): **[chưa rõ] Q4.** SwiftTerm supports it
  and the existing input tests cover it (`TerminalKittyAllKeysInputTests.swift`); whether Claude Code needs it
  (Shift+Enter) is decided from the recorded Claude session (T16). Until then the query gets no reply, so
  programs fall back to legacy keys.
- **OSC:** 0 and 2 (title), 1 (icon name, ignored), 7 (cwd, stored only), 8 (hyperlinks), 10/11/12 queries
  (answered from the theme; vim and TUIs use them to pick light/dark), 52 (see security), 104/110/111/112 resets.
  Everything else ignored. [yêu cầu + lựa chọn thiết kế]
- **DCS:** DECRQSS for SGR, DECSTBM, DECSCUSR only; XTGETTCAP answers "not available" (`DCS 0 + r ST`); sixel,
  tmux passthrough and others ignored. [lựa chọn thiết kế]
- **Not supported:** sixel and kitty graphics, DECCOLM 132 columns (ignored), bidi, VT52 mode, 8-bit C1, mouse 1005
  and 1015 encodings, window manipulation other than the title stack. [lựa chọn thiết kế]

### D6. Renderer (TerminalKit)
- **`TerminalGridView: NSView`**, layer-backed (`wantsLayer`, `layerContentsRedrawPolicy = .onSetNeedsDisplay`),
  `isFlipped`. No Metal: removes the Metal Toolchain prerequisite. [lựa chọn thiết kế]
- **CoreText glyph runs:** per row, runs of equal style are shaped with `CTFont` glyph lookup and drawn with
  `CTFontDrawGlyphs` at exact `column × cellWidth` positions, so the grid never drifts. Missing glyphs use the font
  cascade (`TerminalFontResolver`, now for **all** weights and italics: fixes the SwiftTerm-era limitation), then
  `CTFontCreateForString`. Wide characters are centred over two cells. [yêu cầu]
- **Box drawing** (U+2500–U+257F) and block elements (U+2580–U+259F) are drawn as paths so borders join without
  gaps (Claude Code's input box, htop meters). [lựa chọn thiết kế]
- **Cell metrics** from the font: width = advance of "M" rounded to device pixels; height = ascent + descent +
  leading, rounded. Rows are drawn top to bottom with all backgrounds first, and a dirty row also redraws its
  neighbours, so stacked Vietnamese diacritics (Ẫ, Ổ, Ệ) that overflow the row are never cut or overdrawn.
  [yêu cầu: Vietnamese, from step 10]
- **Dirty-row redraw:** the view asks for a snapshot of dirty rows on the next display frame
  (`NSView.displayLink(target:selector:)`, macOS 14) and invalidates only those rects; the display link runs only
  while something is dirty or the cursor blinks, so an idle terminal uses no CPU. [yêu cầu]
- **Synchronized output (2026):** while set, snapshots are held back until reset or
  `TerminalKitTiming.synchronizedOutputTimeout` (150 ms), so Claude Code redraws without flicker. [yêu cầu]
- **Theme tokens:** `TerminalTheme` from CoreKit (foreground, background, cursor, selection, 16 ANSI). Applied live
  by `apply(theme:)` exactly as today (`TerminalAppearanceSync`). Bold uses the bold face, not bright colours.
  Dim (SGR 2) uses the theme's dim rule (the open contrast question in STATE stays where it is). [yêu cầu]
- **Font from Settings, zoom:** `apply(fontName:size:)` re-measures cells, recomputes rows/cols, sends
  `TIOCSWINSZ`; View > Bigger/Smaller/Actual Size keeps working through `CodeFontZoom`. [yêu cầu]
- **Cursor:** block / underline / bar, blinking or steady (DECSCUSR and a Settings default), hollow block when the
  window is not key, blink period `TerminalKitTiming.cursorBlinkInterval`, no blink with Reduce Motion. [yêu cầu]
- **IME marked text** is drawn at the cursor with an underline and is never sent to the program. [yêu cầu]

### D7. Input (TerminalKit + TerminalCore encoders)
- **`NSTextInputClient` implemented in full** on `TerminalGridView`: `insertText` (plain or attributed, with the
  existing `TextInputReplacement` rule for `replacementRange`), `setMarkedText`/`unmarkText`, `markedRange`,
  `selectedRange`, `firstRect(forCharacterRange:)` at the cursor (candidate window), `doCommand(by:)`.
  `keyDown` sends printable text through `interpretKeyEvents` so OpenKey's synthetic Backspace + replacement events
  and Telex composition arrive as in AppKit text views. **Vietnamese with OpenKey/Telex is a hard requirement.**
  The step-10 sequences (`OpenKeyPushSequences.swift`, `TerminalTextInputSequenceTests.swift`) are ported to the new
  view and must pass byte for byte. [yêu cầu]
- **Key encoding** is a pure function in TerminalCore: (key, modifiers, modes) → bytes. xterm conventions: cursor
  keys normal/application (DECCKM), keypad modes, `CSI 1;m X` modifier forms, F1–F20, Home/End/PgUp/PgDn/Insert/
  Delete, Backspace = DEL, Ctrl+letter and Ctrl+@ / [ / \ / ] / ^ / _, Ctrl+Space = NUL. ⌘ combinations are never
  sent; `performKeyEquivalent` lets menu shortcuts through (existing `TerminalMenuKeyEquivalentTests`,
  `TerminalZoomKeyEquivalentTests` ported). [yêu cầu]
- **Option as Meta:** Settings key `terminal.optionAsMeta` with values off / left / right / both; Meta sends ESC +
  key. Default **[chưa rõ] Q3** (Claude Code's Option+Enter newline needs Meta; non-US layouts need Option to
  compose). [yêu cầu: setting]
- **Mouse reporting:** modes 1000/1002/1003 with SGR 1006 encoding (legacy X10 encoding only for columns/rows
  ≤ 223); wheel = buttons 64/65; Shift held bypasses reporting so the user can always select. Alternate scroll:
  with the alternate screen active and no mouse mode, the wheel sends cursor up/down (less, git pager, man). [yêu cầu]
- **Selection:** drag (character), double-click (word; word characters in `TerminalDefaults.wordCharacters`),
  triple-click (line, following soft wraps), Shift-click extends, auto-scroll while dragging past an edge, selection
  survives output until the selected rows change. **Copy** trims trailing blanks and joins soft-wrapped lines.
  [yêu cầu]
- **Paste:** `\n` → `\r`; with 2004 the text is wrapped in `ESC [200~ … ESC [201~` and any `ESC [201~` or other ESC
  inside the pasted text is removed first (paste injection); without 2004, C0 controls other than TAB/CR are
  removed. Multi-line paste confirmation without 2004: **[chưa rõ] Q11.** [yêu cầu + lựa chọn thiết kế]
- **Find:** ⌘F in a focused terminal opens a find bar over screen + scrollback (case-insensitive by default,
  regex off), next/previous, highlights; the search is a pure TerminalCore function; the shortcut comes from
  `ShortcutRegistry`. [yêu cầu]
- **Focus events (1004):** `CSI I` / `CSI O` on key-window and first-responder changes. [yêu cầu]

### D8. Accessibility basics
- The view's role is `.textArea` with the localized label "Terminal"; value = visible screen text; the insertion
  point is the cursor; selected text and range, `line(for:)`, `string(for:)` and `frame(for:)` implemented;
  `.valueChanged` posted at most every `TerminalKitTiming.accessibilityNotifyInterval` (500 ms). Content is never
  logged. VoiceOver reading of the visible screen and the cursor line is the bar; full scrollback navigation is
  later. [lựa chọn thiết kế]

### D9. Security defaults
- **OSC 52 clipboard write: off by default** (`ClipboardWritePolicy.deny`, as today). Whether an opt-in is a Settings
  switch or a per-session prompt: **[chưa rõ] Q2.** [yêu cầu]
- **No clipboard read, ever:** `52;c;?` is ignored with no reply, and there is no API to enable it. [yêu cầu]
- **Links:** OSC 8 and auto-detected URLs open only on ⌘-click, only for `http`, `https` and `file` schemes
  (case-insensitive, parsed with `URLComponents`; anything else does nothing). Hovering with ⌘ shows the target
  in a tooltip before the click. `file` links never launch applications or scripts: **[chưa rõ] Q5** (open in
  Kite's editor vs reveal in Finder). [yêu cầu]
- **Titles (OSC 0/2):** C0, C1, DEL and bidi controls (U+202A–U+202E, U+2066–U+2069) removed, whitespace collapsed,
  capped at `TerminalLimits.maxTitleLength` (256 characters). **Title reports (CSI 20t/21t) send nothing** — now
  possible because we own the reply path (0013 had to send fixed empty strings). [yêu cầu]
- **No reply ever contains bytes the program supplied** (titles, OSC payloads, DCS strings); replies are built only
  from our own state (cursor position, modes, theme colours, version). [lựa chọn thiết kế]
- **Limits** on sequence length (D3), REP, cell clusters, hyperlink table (`maxHyperlinks` 4096 per session,
  oldest unused evicted), scrollback lines and bytes (D4), pending input (D2), bell rate (≤ 1 per
  `TerminalKitTiming.bellMinimumInterval`). [yêu cầu]
- **No network:** TerminalCore imports Foundation only; a lint grep fails on `URLSession`, `Network`, `CFSocket`,
  `NSWorkspace`, `NSPasteboard` outside the one file allowed to use each. [yêu cầu]
- **Never log terminal content:** no bytes, text, titles, URLs, cwd, process names or environment values; only
  counts, sizes, modes and timings, as `privacy: .public` numbers. [yêu cầu]
- **XTVERSION** answers the app name and version from `Bundle.main` (CLAUDE.md §4), nothing else. [lựa chọn thiết kế]

### D10. Performance budgets and how they are measured
Measured on Apple Silicon, Release (`-c release`), opt-in (`KITE_PERF_TESTS=1`), 3 runs, min/median/max, by
`make perf-terminal` (new; like `perf-search`). Numbers are first targets [lựa chọn thiết kế; Q13]; T17 records the
baseline and SwiftTerm v1.19.0's numbers on the same fixtures.
- **Core throughput (headless):** feeding a generated 50 MB fixture into `TerminalCore` at 120×40 with 10 000
  scrollback lines: plain ASCII ≥ 150 MB/s; mixed (SGR colours, truecolor, Vietnamese NFC/NFD, CJK, emoji) ≥ 50 MB/s;
  and never slower than SwiftTerm's headless terminal on the same fixture while it is still in the tree.
- **End to end:** `cat` of a 50 MB file in a real session (real PTY, real view in an offscreen window): last byte
  on screen ≤ 2.0 s after start; the main thread never stalls > 50 ms (a heartbeat timer on main records gaps).
- **Keystroke to glyph:** a test types 200 characters into `cat -u` in a real session; per key, the time from
  `keyDown` to the end of the `draw(_:)` that shows the echoed glyph (`os_signpost` intervals; no content in the
  signposts): median ≤ 8 ms, p99 ≤ 16 ms (excludes display scan-out).
- **Memory:** one session with 10 000 full 200-column scrollback rows ≤ 40 MiB; scrollback never exceeds
  `maxScrollbackBytes`.
- **Idle:** a session at a prompt with a blinking cursor uses < 0.5 % CPU over 30 s (`make perf-memory` method).

### D11. Migration
- **Switch:** Settings key `terminal.engine` (`TerminalEngineChoice`: `.swiftTerm`, `.kite`), default `.swiftTerm`
  until parity; read by `AppEnvironment` when it creates each new session's provider (running tabs keep their
  engine). Shown in Settings > Terminal as "Terminal engine (beta)" — or hidden: **[chưa rõ] Q9**. No build flag:
  a runtime switch lets the user compare both in one build. [lựa chọn thiết kế]
- **Parity checklist** (spec §"Parity checklist"): the recorded-session replays pass; the manual vttest-style list
  passes; Claude Code (prompt, streaming, permission dialogs, Esc to interrupt, Shift/Option+Enter, slash menu,
  paste of a long prompt, resize while streaming), vim (insert, visual, splits, `:term` off, mouse, undercurl),
  htop (meters, F-keys, mouse), less and `git log`/`git diff` pager (scroll, search, wheel), fzf (preview, mouse);
  Vietnamese OpenKey/Telex and Press-and-Hold live; close-confirm, zoom, themes, multi-window; budgets met.
- **Flip:** after the user signs the checklist, the default becomes `.kite` for one release-candidate period.
- **Removal (T20):** delete the SwiftTerm dependency and `Package.resolved` pins, every `SwiftTerm*` source and test,
  `KiteTerminalView`, `TerminalDelegateProxy`, `TerminalThemeMapping`'s SwiftTerm parts, the `terminal.engine`
  key (stored values ignored), `SWIFTTERM_*` and the `audit` target in the Makefile, `-skipPackagePluginValidation`,
  the Metal Toolchain prerequisite, `verify-pins` entries; rewrite `AppTests/Support/SampleTerminalOutput.swift`
  on TerminalCore. ADRs 0002, 0003 (if only SwiftTerm-related) and 0013 become "Superseded by 0031". CLAUDE.md §2
  wording changes only with the user's approval (Q14). [yêu cầu]

## Alternatives considered
- **Vendor SwiftTerm into the repo (fork and trim)** — rejected by the user's decision: it keeps ~41k lines we did
  not write and would have to audit and maintain anyway, plus its behaviours we already patch around (OSC 52,
  title reports, IME, internal font set). (DECISIONS 2026-11-04.)
- **Use Terminal.app (or another external terminal) outside the app** — rejected (not recorded in sources as
  evaluated; follows from the product): the terminal is a core part of Kite (CLAUDE.md §1), with tabs per project
  window, close-confirm, themes and zoom; an external window loses all of that.
- **Port libvterm (C) or another emulator core** — rejected: it is still third-party code, which is exactly the
  risk the user wants removed; a C port also brings C memory-safety risk into the parser that faces untrusted bytes.
- **Write our own** — chosen by the user. Cost: a large, multi-step effort (plan T1–T20) and a period with two
  engines in the tree.
- Inside the design: **an actor for the engine** instead of reader thread + lock — not chosen: per-chunk `await`
  needs an extra buffer to keep backpressure and makes the per-frame snapshot asynchronous; kept as an option if
  the lock shows contention in T17. **`forkpty` from Swift** — kept only as fallback (b) in D2. **Metal renderer**
  — not chosen: CoreText dirty-row drawing is expected to meet the budgets without the toolchain; T17 decides if not.

## Consequences
### Positive
- No third-party code in the shipped app; after removal no build plugin, no `-skipPackagePluginValidation`, no
  Metal Toolchain, no networked `make audit` for the terminal.
- Security behaviour (OSC 52, title reports, links, limits) is ours by construction, not patched around.
- IME, font cascade for all weights, and Vietnamese rendering can be fixed at the source.
- A pure, fuzzed, fixture-tested core that we fully understand.
### Negative
- Large effort and a long tail of compatibility bugs that SwiftTerm had already met; parity must be shown by tests
  and live use, not assumed.
- Two engines coexist until removal: more code, a switch to test both ways, larger test time.
- Some features SwiftTerm has (sixel, kitty graphics, bidi) are dropped.
### Follow-ups
- Answer the questions in the plan (Q1–Q15).
- The T2 spike (round A) decides the spawn method (D2).
- Supersede 0013 (and parts of 0002/0003) at removal; amend CLAUDE.md §2 with the user's approval.
- Spec: [`../spec/terminal-emulator.md`](../spec/terminal-emulator.md). Plan:
  [`../slp/briefs/T0-own-terminal-plan.md`](../slp/briefs/T0-own-terminal-plan.md).

## Evidence
- Current API read on main `f80d17e`: `Packages/CoreKit/Sources/CoreKit/Terminal*.swift`,
  `Packages/TerminalKit/Sources/TerminalKit/*.swift`, `App/ViewModels/TerminalAppearanceSync.swift`,
  `App/Views/TerminalHost*.swift`, `App/Settings/AppSettings.swift`, `AppTests/Support/SampleTerminalOutput.swift`.
  `grep -rn "import SwiftTerm" App AppTests` → only `AppTests/Support/SampleTerminalOutput.swift`.
- **SwiftTerm was read only to list behaviours**, at `build/SourcePackages/checkouts/SwiftTerm/Sources/SwiftTerm`
  (pin `464df52`): the file list, and the DEC private mode / ANSI mode case labels of the DECSET, DECRST and
  DECRQM switches in `Terminal.swift` (mode numbers only, e.g. 1000–1007, 1015, 1016, 2004, 2026, 2500, 2501).
  No code was copied or paraphrased into these documents. Earlier facts about SwiftTerm come from ADR 0013 and
  brief 10.
- No numbers in D10 have been measured yet; they are targets.

## References
- [DECISIONS — 2026-11-04 User decision: replace SwiftTerm with Kite's own terminal](../DECISIONS.md#2026-11-04--user-decision-replace-swiftterm-with-kites-own-terminal)
- Related ADRs: [0002](0002-swiftterm-pinned-by-commit.md), [0003](0003-lock-enforcement-verify-pins.md),
  [0007](0007-login-shell-environment.md), [0012](0012-terminal-session-view-anyobject.md),
  [0013](0013-terminal-escape-sequence-security.md), [0017](0017-typed-settings.md),
  [0018](0018-terminal-session-lifecycle.md), [0020](0020-terminal-environment.md),
  [0021](0021-logging-policy.md), [0028](0028-adjustable-font-size.md)
- Brief [`10-terminal-polish.md`](../slp/briefs/10-terminal-polish.md) (IME and OpenKey facts)
- Spec [`terminal-emulator.md`](../spec/terminal-emulator.md); plan [`T0-own-terminal-plan.md`](../slp/briefs/T0-own-terminal-plan.md)
