# Kite terminal emulator — requirements and test plan

**Version:** 0.1 (design, nothing built) · **Date:** 2026-11-04 · **Architecture:**
[ADR 0031](../decisions/0031-own-terminal-emulator.md) · **Plan:** [`T0-own-terminal-plan.md`](../slp/briefs/T0-own-terminal-plan.md)

Kite's own terminal (PTY + VT parser + screen model + AppKit renderer) replaces SwiftTerm. This file lists what it
must do, with stable IDs, and how each requirement is checked. It follows the format of the main spec
([README](README.md)): IDs, statement, acceptance, source. When a requirement is built and verified, it moves into
`02-functional.md` / `03-non-functional.md` / `06-traceability.md` under the same ID.

**Labels:** [yêu cầu] requirement from the user, CLAUDE.md or an accepted decision · [lựa chọn thiết kế] design
choice (reason in ADR 0031) · [chưa rõ] open, see the plan's questions (Qn).

**Verification codes:** **U** unit test (TerminalCoreTests) · **F** fixture replay / snapshot test · **Z** fuzz test ·
**I** integration test with a real PTY or a real view (TerminalKitTests) · **A** hosted app test (KiteTests) ·
**P** opt-in performance test (`make perf-terminal`) · **M** manual check (checklist below) · **R** code review/grep.

**Target programs** (the parity bar): Claude Code, vim, htop, less, `git log`/`git diff` pager, fzf. [yêu cầu]

---

## 1. PTY and process (TE-PTY)
| ID | Statement — Kite shall … | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-PTY-01 | open a PTY with `posix_openpt`/`grantpt`/`unlockpt`/`ptsname_r`; master is close-on-exec | session starts; `fcntl(F_GETFD)` has `FD_CLOEXEC` | I | [yêu cầu] |
| TE-PTY-02 | spawn the login shell (argv[0] `-name`) in the project root with the environment from `TerminalEnvironmentBuilder` | in a real session `echo $0` → `-zsh` (for zsh), `pwd` = root, `$TERM` = `xterm-256color`, `$COLORTERM` = `truecolor` | I | [yêu cầu] |
| TE-PTY-03 | make the slave the child's controlling terminal | `tcgetpgrp(slave)` from the child = its pgid; Ctrl-C (0x03) ends a foreground `sleep 100`; `LibprocForegroundProcessInspector` reports `.running(["sleep"])` | I | [yêu cầu] spawn method [chưa rõ] Q7 |
| TE-PTY-04 | give the child only fds 0/1/2, default signal handlers and an empty signal mask | child `ls /dev/fd` shows 0,1,2 (+ the listing's own); `trap -p` shows no inherited ignores | I | [lựa chọn thiết kế] |
| TE-PTY-05 | set `IUTF8` and standard control characters on the slave | `stty -a` in the session shows `iutf8`, `erase = ^?` | I | [lựa chọn thiết kế] |
| TE-PTY-06 | send `TIOCSWINSZ` (rows, cols, pixels) before spawn and on every grid size change | `stty size` matches the grid after start and after a resize and a zoom | I | [yêu cầu] |
| TE-PTY-07 | read the master on a dedicated thread, never on main | a test asserts the reader is not the main thread; main-thread heartbeat gap < 50 ms during `cat` of 50 MB | I, P | [yêu cầu] |
| TE-PTY-08 | apply backpressure: stop reading while the engine parses | a writer of 200 MB of output blocks in `write` (observed by its progress) while parsing lags; resident memory stays < 2× scrollback cap | I | [yêu cầu] |
| TE-PTY-09 | write input without blocking main; pending input capped at `Limits.maxPendingInput`, overflow is a visible error | paste 2 MiB into `sleep 100` (no reader) → error shown, no hang | I, A | [lựa chọn thiết kế] |
| TE-PTY-10 | detect exit once, reap through `ChildProcessReaper`, keep [0018](../decisions/0018-terminal-session-lifecycle.md) semantics (terminate non-blocking, SIGKILL after grace, deinit cleanup) | the existing lifecycle tests run against the new session and pass | I | [yêu cầu] |
| TE-PTY-11 | answer `foregroundActivity()` exactly as today | `ForegroundActivityTests` ported and passing | I | [yêu cầu] |

## 2. Parser (TE-PAR)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-PAR-01 | implement the VT500 parser states (ground, escape, escape-intermediate, CSI entry/param/intermediate/ignore, DCS entry/param/intermediate/passthrough/ignore, OSC string, SOS/PM/APC string) | one test per state transition class, driven by byte fixtures | U | [yêu cầu] |
| TE-PAR-02 | decode UTF-8 with sequences split across any read boundary | every split point of every fixture gives the same actions as the unsplit input | U, Z | [yêu cầu] |
| TE-PAR-03 | map invalid, overlong, surrogate and truncated UTF-8 to U+FFFD without eating the next ESC/C0 | fixtures from the Unicode "best practice" cases (written by us) | U | [yêu cầu] |
| TE-PAR-04 | execute C0 in every state except strings; CAN/SUB abort a sequence; ESC inside a string begins ST | fixtures | U | [yêu cầu] |
| TE-PAR-05 | accept 7-bit C1 (`ESC @`…`ESC _`); drop decoded U+0080–U+009F | fixtures; `U+009B` followed by `2J` prints nothing and does not clear | U | [lựa chọn thiết kế] |
| TE-PAR-06 | parse parameters with defaults, empty params and colon sub-parameters | `CSI ;5H`, `CSI 38:2::1:2:3m`, `CSI 4:3m` give the expected typed params | U | [yêu cầu] |
| TE-PAR-07 | enforce `TerminalLimits`: ≤ 32 params, value ≤ 65 535, ≤ 4 intermediates, OSC ≤ 4 KiB, DCS ≤ 4 KiB; an over-limit sequence is dropped and the parser returns to ground | fixtures at limit and limit+1 | U, Z | [yêu cầu] |
| TE-PAR-08 | never crash, hang or grow without bound on any byte input | fuzz invariants (§ Fuzzing) | Z | [yêu cầu] |
| TE-PAR-09 | be a pure Foundation-only type, Sendable value, no I/O | `grep -n "^import" Sources/TerminalCore` shows only Foundation | R | [lựa chọn thiết kế] |

## 3. Screen model (TE-SCR)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-SCR-01 | keep a grid of cells (scalar or cluster, width, style, hyperlink) | snapshot tests | U, F | [yêu cầu] |
| TE-SCR-02 | give wide characters (East Asian W/F, emoji presentation, a text-default emoji + VS16 per FR-TERM-50) two cells and keep them whole on overwrite, erase, insert and delete | fixtures: overwrite the head or the tail of a wide char blanks both halves | U | [yêu cầu]; width data [chưa rõ] Q6 |
| TE-SCR-03 | attach combining marks to the previous cell (cap 8 scalars) | `e` U+0302 U+0301 renders one cell "ế"; 20 marks keep 8 | U | [yêu cầu] |
| TE-SCR-04 | implement autowrap with the pending-wrap flag and mark soft wraps | a full-width line + one char wraps once; CR at the last column does not wrap | U | [yêu cầu] |
| TE-SCR-05 | implement scroll regions, origin mode, IL/DL/SU/SD inside the region | fixtures from the vttest-style list (written by us) | U, F | [yêu cầu] |
| TE-SCR-06 | implement tab stops (default 8, HTS, TBC, CHT, CBT) | fixtures | U | [yêu cầu] |
| TE-SCR-07 | implement DECSC/DECRC (cursor, style, charset, origin, wrap flag) and SCOSC/SCORC | fixtures | U | [yêu cầu] |
| TE-SCR-08 | implement normal and alternate screens with 47/1047/1048/1049 semantics | fixtures: 1049 saves cursor, clears alt, restores normal screen untouched | U, F | [yêu cầu] |
| TE-SCR-09 | keep scrollback in a ring buffer capped by lines (`terminal.scrollbackLines`) and by bytes (`maxScrollbackBytes`) | push 1M lines → count = cap, memory below cap; `CSI 3J` empties it | U, P | [yêu cầu]; default [chưa rõ] Q1 |
| TE-SCR-10 | reflow soft-wrapped lines on width change (normal screen + scrollback), crop/pad the alternate screen | fixtures: 120→40→120 cols restores the original lines; cursor stays on its logical char | U | [lựa chọn thiết kế] Q12 |
| TE-SCR-11 | support DEC Special Graphics via G0/G1, SI/SO | `ESC(0 lqk ESC(B` shows `┌─┐` | U | [yêu cầu] |
| TE-SCR-12 | track dirty rows and scroll deltas | a single `CUP`+print marks exactly one row | U | [lựa chọn thiết kế] |
| TE-SCR-13 | clamp every cursor movement and count to the screen | fuzz invariant: cursor always inside the grid | U, Z | [yêu cầu] |

## Supported sequences (TE-SEQ)
Each row is one requirement (TE-SEQ-NN). "Needed by" says which target program depends on it (from public knowledge
of these programs and to be confirmed by the recorded sessions, T16). All [yêu cầu] unless marked.

| ID | Sequence | Behaviour | Needed by |
|---|---|---|---|
| TE-SEQ-01 | C0: BEL BS HT LF VT FF CR SO SI CAN SUB ESC | standard; BEL rate-limited; ENQ: no reply | all |
| TE-SEQ-02 | `ESC D` IND, `ESC E` NEL, `ESC M` RI, `ESC H` HTS | standard | less, vim (RI scroll-back) |
| TE-SEQ-03 | `ESC 7`/`ESC 8` DECSC/DECRC, `CSI s`/`CSI u` SCOSC/SCORC | save/restore | vim, Claude Code |
| TE-SEQ-04 | `ESC c` RIS, `CSI ! p` DECSTR | full/soft reset (scrollback kept on DECSTR) | shells (`reset`) |
| TE-SEQ-05 | `ESC =`/`ESC >` DECKPAM/DECKPNM | keypad mode | vim, less |
| TE-SEQ-06 | `ESC ( 0/B`, `ESC ) 0/B` | charsets | ncurses ACS (htop on some setups) |
| TE-SEQ-07 | `ESC # 8` DECALN | fill with E | vttest checklist |
| TE-SEQ-08 | CSI `@ A B C D E F G H I J K L M P S T X Z \` a b d e f` | ICH CUU CUD CUF CUB CNL CPL CHA CUP CHT ED EL IL DL DCH SU SD ECH CBT HPA HPR VPA VPR HVP | all |
| TE-SEQ-09 | `CSI 3 J` | clear scrollback | `clear` (zsh), Claude Code `/clear` |
| TE-SEQ-10 | `CSI b` REP | repeat last printed char, capped at rows × cols | ncurses |
| TE-SEQ-11 | `CSI g` TBC | clear tab stops | tset |
| TE-SEQ-12 | `CSI r` DECSTBM | scroll region | vim, less, htop |
| TE-SEQ-13 | `CSI h/l` (4 IRM, 20 LNM) | ANSI modes | readline (IRM rare) |
| TE-SEQ-14 | `CSI ? h/l`: 1, 5, 6, 7, 12, 25, 47, 1047, 1048, 1049 | DEC modes | vim, less, htop, fzf |
| TE-SEQ-15 | `CSI ? 1000/1002/1003 h/l`, `CSI ? 1006 h/l` | mouse reporting, SGR encoding | vim `mouse=a`, htop, fzf, Claude Code (if it enables it) |
| TE-SEQ-16 | `CSI ? 1004 h/l` | focus in/out `CSI I`/`CSI O` | vim (FocusGained), Claude Code |
| TE-SEQ-17 | `CSI ? 1007 h/l` | alternate scroll (wheel → arrows in alt screen); default on | less, git pager, man |
| TE-SEQ-18 | `CSI ? 2004 h/l` | bracketed paste | zsh, vim, Claude Code |
| TE-SEQ-19 | `CSI ? 2026 h/l` | synchronized output (hold frames ≤ 150 ms) | Claude Code |
| TE-SEQ-20 | `CSI ? Pm $ p`, `CSI Pm $ p` DECRQM | report 1 set / 2 reset / 0 unknown (2031 included, TE-SEQ-39) | Claude Code (2026 probe), vim |
| TE-SEQ-21 | `CSI Ps SP q` DECSCUSR 0–6 | cursor shape and blink | vim (insert bar), Claude Code, zsh vi-mode |
| TE-SEQ-22 | SGR: 0 1 2 3 4 4:0–4:5 5 6 7 8 9 21 22–29 30–37 38;5 38;2 38:2:: 38:5 39 40–47 48 (same) 49 53 55 58 59 90–97 100–107 | attributes, 16/256/truecolor; blink drawn steady | all; undercurl + 58: vim spell, LSP-free diagnostics |
| TE-SEQ-23 | `CSI c` DA1, `CSI > c` DA2 | fixed replies (VT220-class with ANSI colour; Kite id in DA2) | vim, ncurses, Claude Code |
| TE-SEQ-24 | `CSI 5 n`, `CSI 6 n`, `CSI ? 6 n` | status OK, cursor position | readline, fzf, Claude Code |
| TE-SEQ-25 | `CSI > q` XTVERSION | `DCS > \| <app> <version> ST` from `Bundle.main` | vim, Claude Code (terminal detection) |
| TE-SEQ-26 | `CSI 22 t` / `CSI 23 t` | push/pop title stack (depth ≤ 10) | vim |
| TE-SEQ-27 | `CSI 20 t`, `CSI 21 t`, other XTWINOPS | **no reply**; resize/move/raise ignored | — (security) |
| TE-SEQ-28 | OSC 0, 2 | window/tab title, sanitized (TE-SEC-04) | shells, vim, Claude Code |
| TE-SEQ-29 | OSC 1 | icon name, ignored | — |
| TE-SEQ-30 | OSC 7 | cwd `file://host/path`, host must be empty, `localhost` or this host; stored only | zsh/fish prompts |
| TE-SEQ-31 | OSC 8 | hyperlinks with optional `id=`; URI ≤ 2 KiB | Claude Code, `ls --hyperlink`, git (some) |
| TE-SEQ-32 | OSC 10 / 11 / 12 `?` | reply with theme foreground / background / cursor as `rgb:rrrr/gggg/bbbb` | vim (`background`), Claude Code theme detect |
| TE-SEQ-33 | OSC 104 / 110 / 111 / 112 | reset palette / colours to the theme (OSC 4 set is ignored) | vim on exit |
| TE-SEQ-34 | OSC 52 | write: policy (TE-SEC-01); read: ignored, no reply | — |
| TE-SEQ-35 | DCS `$ q` DECRQSS for `m`, `r`, `SP q` | report current state; others "invalid" | vim |
| TE-SEQ-36 | DCS `+ q` XTGETTCAP | always "not available" (`DCS 0 + r ST`) | vim |
| TE-SEQ-37 | kitty keyboard `CSI ? u`, `CSI > Ps u`, `CSI < Ps u`, `CSI = Ps ; m u` | [chưa rõ] Q4; until decided: no reply to the query | Claude Code (Shift+Enter?) |
| TE-SEQ-38 | everything else (sixel, kitty graphics, DECCOLM, DECLRMM, VT52, 1005/1015, OSC 4 set, OSC 1337) | ignored safely. Step 49 (FR-TERM-19): OSC 133 `A`/`C`/`D[;exit]` mark the cursor's row of the normal screen (kept through scrollback, reflow and the cap; cleared with the row or by ED; no fresh line; other letters, malformed payloads and the alternate screen: ignored); OSC 633 is queued whole for the host, which decodes it with the session's nonce | zsh with Kite's shell integration [lựa chọn thiết kế] |
| TE-SEQ-39 | `CSI ? 2031 h/l`, `CSI ? 996 n` (Contour dark/light mode protocol; Kite engine only, KX-04) | `CSI ? 996 n` → `CSI ? 997 ; 1 n` (dark) or `CSI ? 997 ; 2 n` (light). Dark = WCAG relative luminance of the OSC 11 report background below the equal-contrast point (≈ 0.179). With 2031 set, the same report is sent unprompted when a theme or appearance change flips dark ↔ light; setting the mode, or a change with the same darkness, sends nothing. RIS resets 2031, DECSTR keeps it; fixed bytes only (TE-SEC-05) | agents that pick a palette at start (Supervisor decision "DEC mode 2031"); listeners not checked |

## 4. Renderer (TE-REN)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-REN-01 | draw with CoreText glyphs at exact cell positions in a layer-backed `NSView` | snapshot PNGs (existing pipeline `TEST_RUNNER_KITE_SNAPSHOT_DIR`) at 100 % and 200 % | A, M | [yêu cầu] |
| TE-REN-02 | use the font from Settings with the symbol cascade for every weight and italic; the cascade's first entry draws only `⎾ ⎿`, scaled to the SwiftTerm cell top (step 43); then Menlo, Apple Symbols, Zapf Dingbats; a one-cell scalar never draws from a colour emoji font when a text font has it (FR-TERM-51, step 50 X4) | `✻` and `⎿` render in bold and regular (glyph's font ≠ LastResort); `⎿` in the SwiftTerm engine covers the pixel rows of `└` (± 1 device pixel) in regular, bold and italic with a named font, regular with the system font (`SwiftTermTechnicalSymbolPixelTests`, `TerminalCellFittedFallbackTests`) | I | [yêu cầu] |
| TE-REN-03 | draw box-drawing and block elements, and the technical line symbols `⎸ ⎹ ⎺ ⎻ ⎼ ⎽ ⎾ ⎿` (U+23B8–U+23BF, step 43), as paths | Claude Code input box joins without gaps at 12–20 pt, 1× and 2×; `⎿` spans the cell top to bottom and covers the rows of `└` in every face (`TerminalTechnicalSymbolTests`) | A, M | [lựa chọn thiết kế] |
| TE-REN-04 | not clip or overdraw stacked Vietnamese diacritics | snapshot of `Tiếng Việt: Ẫ Ổ Ở Ệ Ự ằ ẫ ộ ữ` in two adjacent rows, light + dark, then one row rewritten | A, M | [yêu cầu] |
| TE-REN-05 | redraw only dirty rows, on the display link, and run no timer when idle (except cursor blink) | test counts invalidated rects; idle CPU budget TE-PERF-05 | I, P | [yêu cầu] |
| TE-REN-06 | hold frames during synchronized output (≤ `synchronizedOutputTimeout`) | test: frames between `?2026h` and `?2026l` are not published | U, I | [yêu cầu] |
| TE-REN-07 | apply `TerminalTheme` live, 256-colour cube and greys by formula, truecolor exact | `apply(theme:)` repaints existing rows; palette test | U, A | [yêu cầu] |
| TE-REN-08 | re-measure cells on `apply(fontName:size:)`, update rows/cols and `TIOCSWINSZ` | zoom ⌘= / ⌘- / ⌘0 changes `stty size` | I, A | [yêu cầu] |
| TE-REN-09 | draw cursor styles (block/underline/bar, blink/steady), hollow when not key, no blink with Reduce Motion | snapshot + unit test of the blink state machine | U, A | [yêu cầu] |
| TE-REN-10 | draw IME marked text at the cursor, underlined, never sent | test: `setMarkedText("â")` → 0 bytes written, text drawn | I | [yêu cầu] |
| TE-REN-11 | draw underline styles (single, double, curly, dotted, dashed) with SGR 58 colour, strikethrough, overline, inverse, hidden, dim | snapshot | A | [yêu cầu] |
| TE-REN-12 | work in light and dark mode (CLAUDE.md §11) | snapshots in both | A | [yêu cầu] |

## 5. Input, mouse, selection, find (TE-IN)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-IN-01 | implement `NSTextInputClient` fully (insert, marked text, ranges, `firstRect`, `doCommand`) | unit + view tests; candidate window positioned at the cursor (M) | I, M | [yêu cầu] |
| TE-IN-02 | type Vietnamese with OpenKey (Telex, step-by-step off/on, `FixRecommendBrowser` U+202F variant) and with the system Telex/VNI input sources | the 48 step-10 sequences (`OpenKeyPushSequences`, `TerminalTextInputSequenceTests`) give identical bytes on the new view; live check by the user | I, M | [yêu cầu] **hard** |
| TE-IN-03 | honour Press-and-Hold replacement and attributed `insertText` | `TextInputReplacementTests` + view tests | I | [yêu cầu] |
| TE-IN-04 | encode keys as xterm (DECCKM, keypad, `CSI 1;m X`, F1–F20, nav keys, Ctrl combos, Backspace = DEL) | table-driven unit test over every key × modifier × mode | U | [yêu cầu] |
| TE-IN-05 | never send ⌘ combinations; let menu key equivalents through | ported `TerminalMenuKeyEquivalentTests`, `TerminalZoomKeyEquivalentTests` | I | [yêu cầu] |
| TE-IN-06 | Option as Meta per `terminal.optionAsMeta` (off/left/right/both) | unit test per value; Settings UI | U, A | [yêu cầu]; default [chưa rõ] Q3 |
| TE-IN-07 | report mouse in 1000/1002/1003 with SGR 1006 (X10 encoding only ≤ 223); Shift bypasses reporting | encoder unit tests; vim `mouse=a` click/drag (M) | U, M | [yêu cầu] |
| TE-IN-08 | scroll: wheel scrolls scrollback; in alt screen without mouse mode, sends arrows (1007) | test + less/git pager (M) | U, M | [yêu cầu] |
| TE-IN-09 | select by drag, double-click word, triple-click line (follows soft wraps), Shift-click extend, auto-scroll at edges; Select All | selection model unit tests; manual | U, M | [yêu cầu] |
| TE-IN-10 | copy trims trailing blanks and joins soft wraps; wide chars and clusters copied once | unit tests on the copy function | U | [yêu cầu] |
| TE-IN-11 | paste: `\n`→`\r`; bracketed when 2004 with embedded ESC removed; C0 filtered otherwise | unit tests including `ESC[201~rm -rf ~` inside the paste | U | [yêu cầu]; confirm prompt [chưa rõ] Q11 |
| TE-IN-12 | find in screen + scrollback (⌘F from `ShortcutRegistry`), next/prev, highlight, case toggle | search unit tests; app test for the bar | U, A | [yêu cầu] |
| TE-IN-13 | send focus events when 1004 is set | view test | I | [yêu cầu] |
| TE-IN-14 | kitty keyboard protocol progressive enhancement | depends on Q4 | U | [chưa rõ] Q4 |

## 6. Accessibility (TE-A11Y)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-A11Y-01 | expose the view as a text area labelled "Terminal" (localized EN + VI) with the visible text as value | `accessibilityRole() == .textArea`, value equals the screen text | I | [lựa chọn thiết kế] |
| TE-A11Y-02 | expose the cursor as the insertion point and selection as selected text/range; line/range/frame queries | unit tests on the a11y adapter | I | [lựa chọn thiết kế] |
| TE-A11Y-03 | post `valueChanged` at most every `accessibilityNotifyInterval` | timing test with a fake clock | U | [lựa chọn thiết kế] |
| TE-A11Y-04 | VoiceOver reads the cursor line and moves by line in the visible screen | manual (M) | M | [lựa chọn thiết kế] |

## 7. Security (TE-SEC)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-SEC-01 | OSC 52 write is denied by default; an opt-in exists only per Q2 | spy clipboard: 0 writes by default | U, I | [yêu cầu]; opt-in form [chưa rõ] Q2 |
| TE-SEC-02 | never read the clipboard for a program; `52;c;?` gives 0 bytes | spy writer sees 0 bytes; positive control DSR 6n sees a reply | U, I | [yêu cầu] |
| TE-SEC-03 | open links only on ⌘-click, only `http`/`https`/`file` and printed `path:line[:col]` (FR-TERM-26, both engines); `file` and paths never launch an app or script (editor or Finder only) | unit tests on the link policy (javascript:, data:, ssh:, x-man-page:, `FILE:` case, spaces, IDN); fake opener records calls | U, I | [yêu cầu]; file action [chưa rõ] Q5 |
| TE-SEC-04 | sanitize titles: strip C0/C1/DEL/bidi controls, collapse whitespace, cap 256 chars | unit tests | U | [yêu cầu] |
| TE-SEC-05 | never reply with program-supplied bytes; CSI 20t/21t send nothing | a test sets a secret title, sends every report query, asserts no reply contains it and 20t/21t give 0 bytes | U | [yêu cầu] |
| TE-SEC-06 | bound every resource: sequence lengths, params, REP, clusters, hyperlinks, title stack, scrollback lines + bytes, pending input, bell rate | unit tests at each limit; fuzz memory invariant | U, Z | [yêu cầu] |
| TE-SEC-07 | make no network calls; TerminalCore imports Foundation only | lint grep (`URLSession|Network|CFSocket|NSWorkspace|NSPasteboard` outside allowed files) in `make lint` | R | [yêu cầu] |
| TE-SEC-08 | never log terminal content, titles, URLs, cwd, process names or env | review + grep of `Logger` calls in the new files: only numbers/enums are interpolated | R | [yêu cầu] |
| TE-SEC-09 | accept OSC 7 only for local hosts and keep the path as data (never opened) | unit tests | U | [lựa chọn thiết kế] |

## 8. Performance (TE-PERF)
Opt-in, `make perf-terminal`, Release, 3 runs, min/median/max printed as `KITE-TERM-PERF` lines. Numbers are first
targets [lựa chọn thiết kế; Q13]; T17 records baselines and SwiftTerm's numbers on the same fixtures.

| ID | Budget | How measured | Ver. |
|---|---|---|---|
| TE-PERF-01 | Core throughput: plain ASCII ≥ 150 MB/s, mixed ≥ 50 MB/s, and ≥ SwiftTerm headless on the same fixture (while present) | generated 50 MB fixtures (seeded generator in tests, nothing checked in), 120×40, 10 000 lines scrollback, `ContinuousClock` around `feed` | P |
| TE-PERF-02 | `cat` of 50 MB in a real session: ≤ 2.0 s to the sentinel line on screen; main never stalls > 50 ms | real PTY + view in an offscreen window; main-thread heartbeat every 10 ms records gaps | P |
| TE-PERF-03 | Keystroke → glyph: median ≤ 8 ms, p99 ≤ 16 ms | 200 keys into `cat -u`; `os_signpost` from `keyDown` to the end of the `draw(_:)` showing the echo (no content in signposts) | P |
| TE-PERF-04 | Memory: 10 000 full 200-col rows ≤ 40 MiB; never above `maxScrollbackBytes` | `phys_footprint` delta + the engine's own byte count | P |
| TE-PERF-05 | Idle: < 0.5 % CPU over 30 s with a blinking cursor | `make perf-memory` method on the bench bundle | P |
| TE-PERF-06 | Opening a new tab adds < 30 ms on main | signpost around `makeSession` + `start` | P |

## 9. Migration (TE-MIG)
| ID | Statement | Acceptance | Ver. | Label |
|---|---|---|---|---|
| TE-MIG-01 | a typed Settings key `terminal.engine` (`.kite` the default since G1, 2026-11-30; `.swiftTerm` until TE-MIG-05) picks the provider for new tabs | settings round-trip tests; `AppEnvironment` test with both values | U, A | [lựa chọn thiết kế]; visibility [chưa rõ] Q9 |
| TE-MIG-02 | CoreKit `TerminalSession`/`TerminalSessionProvider` unchanged; App code outside `AppEnvironment` and Settings unchanged | diff review | R | [lựa chọn thiết kế] |
| TE-MIG-03 | all existing App terminal tests pass with either engine | KiteTests run twice (parameterized provider) | A | [yêu cầu] |
| TE-MIG-04 | the parity checklist (§ below) is signed by the user before the default flips | checklist in the T19 review | M | [yêu cầu] |
| TE-MIG-05 | after the flip, SwiftTerm, its pins, plugin flag, Metal prerequisite and audit target are removed | `grep -rni swiftterm` in sources/Makefile/project.yml → only docs history | R | [yêu cầu] |

---

## Test strategy

### A. Parser fixture tests (TerminalCoreTests, **U**)
- **Fixtures are byte streams we write ourselves**, as Swift literals or small `.bin` files under
  `Tests/TerminalCoreTests/Fixtures/parser/`, each with the expected action list in a readable text form, e.g.
  `csi params=[38:2::10:20:30] final=m` / `print "ế"` / `osc 8 "id=a;https://x"`.
- Every fixture also runs **split at every byte offset** (two feeds) and **one byte at a time**; results must match
  the single-feed run (TE-PAR-02).
- Generated, not recorded from any other emulator. No fixture is copied from vttest, xterm or SwiftTerm test suites.

### B. Screen-state snapshot tests (**F**)
- A **text snapshot format** owned by us, diff-friendly, e.g.:
  ```
  size 20x4 cursor 2,5 visible block-steady screen=normal scrollback=3 modes=DECAWM,DECTCEM,2004
  |Tiếng Việt          |
  |┌──┐ 中文            |  wrap
  |                    |
  |$ _                 |
  styles: r0 c0-9 fg=#c0ffee bold; r1 c5-8 fg=idx(196) ul=curly ul-color=idx(4)
  links: r1 c0-3 -> https://example.com
  ```
- **Golden files** live next to the fixture; a test helper writes `.actual` files on mismatch, and an env flag
  (`KITE_UPDATE_SNAPSHOTS=1`, local only) rewrites goldens. A Lead reviews every golden change in the diff.
- While SwiftTerm is in the tree, an **opt-in differential report** (`KITE_DIFF_SWIFTTERM=1`) feeds the same bytes to
  SwiftTerm's headless terminal and lists the cells that differ. It is an aid to find our bugs, never an assertion
  and never a source of expected values to copy blindly (each difference is judged against the public xterm
  behaviour). [lựa chọn thiết kế]

### C. Recorded sessions (**F**)
- **Recorder** (test helper, T5): a `TerminalKitTests` utility, opt-in (`KITE_RECORD_SESSION=<name>`), that runs a
  program in our `PseudoTerminal` at a fixed size with a **clean temp `HOME`**, `TERM=xterm-256color`, `LANG=en_US.UTF-8`,
  feeds a **scripted** input list (keys with delays, resizes) and writes an output-only recording:
  `{version, size, events: [ {t_ms, kind: output|resize, bytes|size} ]}` (our own format, `.ktrec` JSON + base64).
  Input bytes are not stored; the script is the input.
- **Scripted, headless, deterministic:** vim (`-u NONE -N` plus a small committed vimrc: insert, visual, split,
  `:set mouse=a`, undercurl highlight, quit), less (a generated file; scroll, `/search`, `G`, `q`), `git log -p`
  and `git diff` through the pager in a temp repo (no global config: `GIT_CONFIG_NOSYSTEM=1`, temp `HOME`),
  htop (`-d 10`, a few seconds, F-keys, quit; output is non-deterministic, so only invariants are asserted:
  no unknown-sequence counters above zero, screen frame drawn, cursor restored), fzf (fixed input list,
  typing, preview off/on, Enter). Programs missing on the machine → test is skipped with a reason (CLAUDE.md §8:
  no machine-state dependence for the default `make test`; recordings are produced once and committed).
- **Claude Code:** recorded interactively **by the user** in a renamed-bundle build (`make run-termrec`: Debug,
  bundle id `<id>.termrec`, its own defaults domain, the recorder compiled in with `-DKITE_TERMINAL_RECORDER` and
  never present in the normal build). Agents never type into it (memory rule). Scenarios: start, prompt, streaming
  answer with a code block, a permission dialog, Esc interrupt, slash menu, Shift+Enter / Option+Enter newline,
  long paste, resize during streaming, `/clear`, exit. Before commit, a Lead greps the recording for the account
  e-mail, paths with the user name and tokens; **whether claude recordings are committed at all is Q8.**
- **Replay tests:** feed a recording into TerminalCore (same chunking as recorded, and also re-chunked randomly
  with a fixed seed) and compare text snapshots at checkpoints and at the end (§B). Also assert: zero "unhandled
  sequence" counters for sequences the program is known to use; every reply the engine would send matches the
  expected list.

### D. Fuzzing (**Z**, part of `make test`, bounded)
- **Random bytes:** seeded SplitMix64 (our own ~15-line generator); 2 000 inputs × 4 KiB per `make test` run
  (< 2 s); `KITE_FUZZ_ITERATIONS` raises it for a long opt-in run (`make fuzz-terminal`, T18: 10 minutes).
- **Grammar-aware:** random sequences built from the parser grammar (CSI with random params/intermediates/finals,
  OSC/DCS of random length up to and over the limits, interleaved UTF-8 fragments, CAN/SUB, random resizes and
  mode toggles, alt-screen swaps).
- **Invariants after every input:** no crash or trap; the grid is rows × cols; the cursor is inside it (or in the
  pending-wrap position); every wide head has its tail; scrollback ≤ line cap and ≤ byte cap; parser back in ground
  after `CAN`; total engine memory below a bound; replies contain no bytes from the input that are not digits or
  our fixed strings; feeding the same input split differently gives the same final snapshot.
- A failing seed is printed and turned into a fixture test.

### E. Integration tests with a real PTY and view (**I**)
- Real shell sessions in temp directories with a clean environment (`TerminalEnvironmentBuilder` + temp `HOME`),
  `printf`/`stty`/`tput` probes; the existing `TerminalInputHarness` approach (real view in an `NSWindow`, recording
  writer) for keys and IME; ported step-10 OpenKey sequences.

### F. App tests (**A**)
- Existing KiteTests terminal suites run with both engines (parameterized `TerminalSessionProvider`); snapshot
  pipeline updated to feed bytes through TerminalCore instead of SwiftTerm's `feed(text:)`.

### G. Manual vttest-style checklist (**M**)
Run by a Peer on the renamed-bundle build (never the user's running Kite), results with screenshots in the step
review. If the user has `vttest` installed, its menus 1, 2, 3, 6, 8 and 11 may be run as an extra reference; it is
an external program, not a dependency.
1. Cursor movement: CUP, relative moves, clamping at edges; DECALN screen + a box drawn with CUP.
2. Autowrap on/off, pending wrap at the last column, CR/LF at the last column.
3. Scroll regions: LF at the bottom margin, RI at the top margin, IL/DL inside and outside the region, origin mode.
4. Tab stops: set, clear one, clear all, CHT/CBT.
5. Erase: ED/EL 0/1/2, ECH, ED 3 with scrollback.
6. Insert/delete chars with wide characters at both ends.
7. Character sets: DEC Special Graphics box; SI/SO.
8. SGR: every attribute, 16/256/truecolor ramps, underline styles + colour, in light and dark.
9. Alternate screen: enter/exit 1049 restores the prompt and scrollback untouched.
10. Reports: DA1, DA2, DSR 6n with origin mode, DECRQM for 2004/2026/2031, XTVERSION, `CSI ? 996 n` in light and
    dark.
11. Mouse: vim `mouse=a` click, drag-select, wheel; htop click; Shift-drag selects text while reporting.
12. Keyboard: arrows in normal/application mode, F1–F12, Home/End, PgUp/PgDn, Ctrl+letters, Option as Meta
    variants, ⌘ shortcuts still reach menus.
13. IME: OpenKey Telex "tiếng Việt", "git push"; macOS Vietnamese Telex; Press-and-Hold "â"; Japanese Kotoeri
    marked text with candidate window at the cursor.
14. Selection/copy/paste: word/line select across a soft wrap; paste multi-line into zsh with and without bracketed
    paste; paste containing `ESC[201~`.
15. Links: OSC 8 and plain URL ⌘-hover tooltip, ⌘-click opens https; `javascript:` and `ssh:` do nothing; file link
    per Q5.
16. Resize: drag the panel while `htop` and Claude Code run; reflow of a long wrapped line in the normal screen.
17. Zoom ⌘= / ⌘- / ⌘0 with Claude Code running; theme switch light/dark while vim is open.
18. Close-confirm: ⌘W with `sleep 100` asks; idle shell closes; quit with a busy tab asks.
19. VoiceOver: reads the cursor line; moves by line.
20. Find: ⌘F finds text in scrollback, next/previous, Esc closes.

## Parity checklist (gate for the default flip, TE-MIG-04)
- [ ] All TE requirements except those marked [chưa rõ] and deferred by the user are Verified.
- [ ] Recorded replays: vim, less, git pager, htop (invariants), fzf, Claude Code (if Q8 allows) pass.
- [ ] Manual checklist §G items 1–20 pass on the renamed bundle; screenshots in the review.
- [ ] User live check (their own machine, their Kite, with the switch on `.kite`): Claude Code daily use for a
      period agreed with the user (suggested one week), Vietnamese typing with OpenKey, vim, htop, less, git pager,
      fzf. Any regression reported → fix step before the flip.
- [ ] Performance TE-PERF-01…06 met or a recorded Supervisor decision accepts the gap.
- [ ] Long fuzz run (`make fuzz-terminal`) clean.
- [ ] Security review of the new code (TE-SEC) by a Peer Reviewer without prior conclusions.

## Traceability
To be added to `06-traceability.md` per step as requirements are verified. Until then every TE requirement is
*Pending*.
