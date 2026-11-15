# Kite — Step 29 git management: design spec (design lead, 2026-11-06)

**Tóm tắt.** Nhánh (branch) dưới tên project trở thành nút bấm duy nhất mở **Branch popup** (card cấp 3, cùng họ với Quick Open) để tìm, chuyển và tạo nhánh. Panel **Changes** có Staged / Changes / Untracked / Conflicted, stage–unstage theo hàng (hover + bàn phím), stage all / unstage all, discard sau hộp thoại xác nhận, và **khu vực commit** ở đáy (message 50/72, Commit ⌘↩, Amend ở mức xác nhận, báo lỗi hook). Bấm một file mở **Diff** trong tab editor (unified trước, split là tuỳ chọn). Chuyển nhánh mang theo thay đổi chưa commit; git từ chối → card lỗi liệt kê file, "Stash and switch" sau xác nhận. Không fetch / pull / push / remote (quy tắc không mạng giữ nguyên).

Labels: **[yêu cầu]** = from `docs/DECISIONS.md` 2026-11-06 (step 29) and CLAUDE.md §5 · **[lựa chọn thiết kế]** = my decision · **[chưa rõ]** = needs the user.

Mock caveats: Pen has no SF fonts (Inter / JetBrains Mono stand in) and no SF Symbols (Lucide stand-ins; real names in §12). Window 1440 × 900 pt, renders @2x. All colours are existing `themes.json` tokens plus the 13 new ones in §9 (`tokens.json`, `contrast.md`, 456 measured pairs, 0 failures).

## 0. Files
| File | What |
|---|---|
| `git.pen` | Pen document (copy of `floating-glass.pen` + the G frames). **Unsaved by the tool** (Export only, no save API, no keystrokes allowed): the user must press ⌘S in Pen on `docs/design/git/git.pen` to persist it. |
| `G01-branch-entry-states.png` | Branch button: rest, hover, pressed, open, focus, detached, no commits, merge, rebase, not a repo. |
| `G02-branch-popup-light.png`, `G03-branch-popup-create-dark.png` | Popup: list sorted by recent commit, current marked; search + inline create + validation error. |
| `G04-switch-and-dialogs-{light,dark}.png` | Progress, git refused (conflicting files), stash confirmation, discard (tracked / untracked), amend confirmation, commit toast, hook failure, popup empty / error. |
| `G05-changes-diff-kite-sky-light.png`, `G06-changes-diff-kite-sky-dark.png` | Changes panel with staging + commit area + unified diff tab (G06: amend on, hunk actions, 71-char summary warning). |
| `G07-changes-merge-hook-paper-light.png` | Paper: merge in progress, conflicted section, conflict diff, hook failure inline. |
| `G08-changes-success-fern-dark.png` | Fern: split toggle, 1-line diff. Its commit success line was removed on 2026-11-09 (§6): the toast is the only surface; the image still shows the line. |
| `G09-diff-states-light.png`, `G10-diff-states-dark.png` | Binary, large, rename, mode change, split view, hunk actions, Changes-row states. |
| `tokens.py` → `tokens.json`, `contrast.md` | 13 new tokens for 6 themes × light/dark, derived from `themes.json`; `python3 -I docs/design/git/tokens.py` → `FAILS: 0`. The Lead ports the rules into `docs/design/themes/git.py` (imported by `themes.py` like `shell.py`/`rail.py`) so `make themes` and the Swift guard cover them. |
| `review/` | `before-*`, `r1-*`, `r2-*`, `after-*`: two self-critique rounds (§13). |

## 1. Branch entry point (sidebar header) [yêu cầu]
The duplicate branch line in Changes is removed [yêu cầu]; the only branch UI is the button under the project name.

| Item | Value | Label |
|---|---|---|
| Button | 22 pt tall, radius 5 (`Layout.Radius.crumb`), padding 0 / 6 / 0 / 4, inner gap 4; content: glyph 11 + label 11 medium + `↑2 ↓1` 11 medium `SecondaryLabel` + `chevron.down` 9 `SecondaryLabel`. Sits at y 48 + 17 under the 13 pt semibold name, 1 pt gap. | [lựa chọn thiết kế] |
| Rest | No plate; glyph + label `AccentText`. | |
| Hover | `HoverFill` plate; cursor pointing hand. 120 ms. | |
| Pressed | `PressedFill` plate. | |
| Open (popup shown) | Chip: `ChipFill` + 1 pt `ChipHighlight` + `ChipShadow` (level 2) while the popup is up. | |
| Keyboard focus | `HoverFill` plate + 2 pt `AccentColor` ring outside. Space / ↩ opens. | |
| Shortcut | **⌃⇧`** in both presets (IntelliJ "Branches…" is ⌃⇧`; not bound in either Kite preset — the ADR 0030 tables bind ⌃` (Kite classic terminal), ⌘` / ⌘⇧` (reserved system window cycling), ⌃⇧= − 0 (JetBrains zoom) — so no conflict; contexts: global). Menu item: **Git ▸ Branches…** (new Git menu also holds Stage All, Unstage All, Commit…, Discard Changes…). | [lựa chọn thiết kế] |
| Detached HEAD | glyph `smallcircle.filled.circle`, label "Detached at 1a2b3c4" in `SecondaryLabel` (existing `git.head.detached`), no ↑↓; popup opens, "current" row is the detached commit. | [yêu cầu] states |
| No commits yet | glyph `arrow.triangle.branch`, "main — No commits yet" `SecondaryLabel` (existing `git.head.unborn`); popup lists only the unborn branch + Create; switching disabled. | |
| Merge / rebase in progress | branch (or detached) + sun pill "Merging" / "Rebasing" (`SunFill` 16 pt r8, `SunText` 10.5 semibold); popup opens but Switch is disabled with the reason "Finish or abort the merge first.", shown above the rows on a `SunFill` plate with `exclamationmark.triangle.fill` in `SunText`; the other rows dim to 0.4 and no row shows the hover plate (UX2-43) | |
| Not a repository | glyph `folder`, "Not a git repository" `SecondaryLabel`; not a button (no hover, no chevron). | |
| Inactive window | 0.6 opacity, as the header. | |

## 2. Branch popup (level 3) [yêu cầu]
Same card as Quick Open (`QuickOpenCard`): `ContentBackground`, radius 12, 1 pt `PanelStroke`, `ChipShadow` y1 b3 + `OverlayShadow` y18 b48, `Scrim` over the window. **Anchored** to the branch button (x = button x, y = button bottom + 8) instead of 120 pt from the top, 560 pt wide (min 420 when the window is narrow; never wider than window − 2 × 80). [lựa chọn thiết kế]

| Part | Spec |
|---|---|
| Field | 44 pt, `arrow.triangle.branch` 15 `SecondaryLabel`, 15 pt text, placeholder "Switch to or create a branch…", `esc` keycap. Typing filters (case-insensitive substring; the match is bold + underlined in rows). |
| Section header | 22 pt: "Local branches" / "Matching branches" 11 semibold `SecondaryLabel`; trailing "by recent commit" 10.5. |
| Row | 40 pt, radius 8, padding 0/10, gap 10: icon plate 24 r6 `CardBackground` (`arrow.triangle.branch` 13; **current branch**: `checkmark` in `AccentText` + "current" pill `AccentSoft`/`AccentText` 10.5 semibold); name 13 medium (`Label`), subject of the last commit 11 `SecondaryLabel` (1 line, middle-truncated); trailing relative date 11 `SecondaryLabel` ("2 min ago", "1 h ago", "Yesterday", "2 days ago", "Last week", then the short date). Sorted by committer date, descending, current first only if it is the most recent (no pinning). |
| Selected row | `SelectionFill` + white text (date white@0.80; plate white@0.20). Hover (mouse) `CardBackground`. |
| Create row | Always present when the query is a valid, non-existing name, below a hairline: `+` plate in `AccentSoft`/`AccentText`, "Create branch “query”" (name in SF Mono 12.5 `AccentText`), line 2 "from <current> · ⌘↩ to create and switch". ↩ on it or ⌘↩ anywhere creates **and switches**. Inline, no sheet. |
| Validation (inline, under the create row, 11 pt `StatusDeletedText` with `exclamationmark.circle`) | "“x” already exists." · "“x” already exists as a directory of refs (x/…). Use another name." · "Branch names can’t contain spaces, “..”, “~”, “^”, “:”, “?”, “*”, “[” or end with “.lock”." (git check-ref-format) · "A branch name can’t start or end with “/”." Create row stays but is disabled (0.45). |
| Empty | "No branch matches “q”" 13 semibold + "Press ↩ to create it from <current>." 11.5. |
| Error (git failed) | `ErrorBannerBackground` row r8 with the first stderr line in 11.5 `Label` and a "Retry" `AccentText` link; the list stays. |
| Loading | Rows skeleton: 3 rows of `CardBackground` bars at 0.6, 400 ms before showing. |
| Keyboard | ↑↓ move, ↩ switch (or create when on the create row), ⌘↩ create from the typed name, esc close, ⌃⇧` toggles. Footer 34 pt on `CardBackground`: keycaps "↑↓ Navigate · ↩ Switch · ⌘↩ Create… · ⌃⇧` Branches". |
| Click outside | Closes the popup, and the same click goes on to what is under it (a terminal pill, the terminal, a tree row): no second click (UX1-05). In the title-bar row and on the branch button it only closes. While a switch or stash runs it does nothing (Cancel only). From the moment the popup is dismissed its scrim takes no click, also during the fade-out (UX1-06). `PopupClickThroughTests`, `PopupScrimClickRouteTests`. |
| Limits | `Limits.branchPopupRows` 200 (more → "Type to filter 412 branches"); `git for-each-ref --sort=-committerdate refs/heads --format=%(refname:short)%00%(committerdate:unix)%00%(subject)` with `-z`-safe NUL separators. |

## 3. Switching with uncommitted changes [yêu cầu]
- Switch runs `git switch <name>` (changes carried) — nothing is shown unless it takes > 400 ms (`Timing.gitProgressDelay`): then the popup content is replaced by the **progress card** (420 wide): `arrow.triangle.2.circlepath`-style spinner plate, "Switching to main…", "Carrying 5 uncommitted changes. Terminals keep running.", 4 pt `AccentColor` bar (indeterminate, `TabStripBackground` track), Cancel (esc → SIGINT). The branch button shows a 11 pt spinner in place of the glyph meanwhile.
- **Git refused** (stderr "would be overwritten by checkout/merge"): card 480 wide, title "Can’t switch to main" with `exclamationmark.circle` plate in `StatusDeletedText`; `ErrorBannerBackground` strip r8 with the first stderr sentence and the conflicting files as 24 pt rows (status letter, icon, name, path); explanation 11.5; buttons Cancel (esc, secondary chip) and **Stash and switch…** (primary). Other errors (lock file, detached operations) show the same card with the raw stderr in SF Mono 11 on `ContentBackground` and only Cancel + Retry.
- **Stash confirmation** (second card, 400 wide, `archivebox` plate `AccentColor`): "Stash 2 changes and switch to main?", body "The changes are kept in a stash named “kite: switch to main”. Nothing is discarded; apply it later from the terminal with `git stash pop`.", Cancel (esc) / **Stash and switch** (↩). Runs `git stash push --include-untracked -m "kite: switch to <name>"` then `git switch`. If the switch still fails, the stash is kept and the error card says so ("Your changes are stashed as stash@{0}.").
- Success: popup closes, the branch button cross-fades (120 ms) to the new name; Changes refreshes.

## 4. Changes panel with staging [yêu cầu]
On the glass, under the navigator row (y 134). Sections in order: **Conflicted** (only during merge/rebase), **Staged**, **Changes**, **Untracked**. Section header 24 pt: title 11 semibold `SecondaryLabel` + count 11; trailing action link 11 medium `AccentText` ("Stage all" / "Unstage all"; hidden when the section is empty). "Nothing staged" 12 `SecondaryLabel` row when Staged is empty.

| Row (24 pt, r6, padding 0/6/0/8, gap 6) | Spec |
|---|---|
| Content | status letter 11 bold (12 pt column, `Status*Text`; conflicted = 16 pt `StatusConflictedBadge` square r4 with white "!"), file glyph 15, name 13 `Label`, path 11 `SecondaryLabel` (clipped, trailing). |
| Hover | `HoverFill`; trailing **row actions** appear: `arrow.uturn.backward` (Discard…) `SecondaryLabel`, then `plus` (Stage) / `minus` (Unstage) in `AccentColor`; each 20 × 20 r5, 13 pt glyph; pressed = `AccentSoft` plate. Conflicted rows show `checkmark` "Mark resolved" (stages the file). Row and header chip share one rule (review B-m7, C-m5): a file open with unsaved edits is asked about first (Save / Don't Save / Cancel: git takes the file on disk; Don't Save keeps the edits in the tab); then the files git lists as conflicted, and only those, are read (their text is never logged); with conflict regions (`<<<<<<<` … `>>>>>>>`) left, a dialog asks "Mark resolved anyway?" (Mark Resolved / Cancel; Esc cancels), otherwise it marks at once. A count that ends once the project is hidden (another project shown in its window) asks nothing. Untracked rows: `plus` stages (`git add`), discard = Move to Trash (§5 dialog). |
| Selected (focused list) | `SelectionFill`, white text, white letter. Opens the diff tab (single click = same tab, reused per ADR 0026 preview rules; double click pins). |
| Selected (unfocused) | `PressedFill` + 1 pt `PanelStroke` + `ChipShadow` (Floating Glass rule). |
| Keyboard | ↑↓ move; **Space** toggles stage/unstage of the focused row (and of a multi-selection); **⌫** opens Discard…; ↩ opens the diff; ⌘A selects all in the section; ⌥⌘S / ⌥⌘U = Stage all / Unstage all (menu items, Changes context). |
| Stage / unstage latency (UX1-09) | One plain row's stage or unstage moves the row at once, before git runs; a failure moves it back and shows the error, and gives back the selection from before the move unless the user selected another row meanwhile (review C-m2). A click on the moved row while git runs selects it at once and opens its diff once git has returned (C-m3). The diff tabs and the commit area hear the status after git, also when that one read fails (C-m4). Multi-row, conflicted and discard operations read the status first, as before. |
| Drag | none (no reordering). |
| Count badge | navigator "Changes" badge = staged + unstaged + untracked + conflicted. |
| Empty | existing "No changes" state; with a repo but clean tree, the commit area still shows (disabled). |

## 5. Discard (destructive) [yêu cầu — confirmation always]
Level-3 card 440 wide, `trash` plate in `StatusDeletedText`, title "Discard changes to <file>?", body states exactly what is lost: "24 added and 2 removed lines in <path> will be lost. Staged changes to this file are kept. This cannot be undone." Buttons: Cancel (esc, default) · **Discard** (`StatusConflictedBadge` fill, white 12.5 semibold). ↩ does **not** confirm (the destructive button is not the default). Untracked: "Move <file> to the Trash?" / "… is not tracked by git. It will be moved to the Trash, where you can restore it." → **Move to Trash** (destructive). Multi-select: "Discard changes to 3 files?" with the file list in the strip. Discard runs `git restore --worktree -- <paths>` (tracked) or moves to Trash (untracked); never `git clean -f`.

## 6. Commit area [yêu cầu]
Pinned to the bottom of the Changes panel (`Layout.commitAreaHeight` 150; 160+ with amend/hook), hairline above, padding 8/4/0/4.

| Part | Spec |
|---|---|
| Message field | 76 pt min (grows to 160), r8, `CommitFieldBackground` (= `CardBackground`), 1 pt `Separator`; focused: 2 pt `AccentColor` ring outside. Summary 13 `Label`; body 12 `Label` after the first blank line; placeholder "Commit message" 13 `SecondaryLabel`@0.8. Bottom meta row: hint "Summary, then a blank line and details" 10.5 `SecondaryLabel` (left; replaced by `history` + "Amending a1b2c3d" in `SunText` when amend is on) and counter SF Mono 10.5 "29/50" (right). |
| Counter colours | ≤ 50 `SecondaryLabel`; 51–72 `CommitLengthWarn` semibold ("71/50"); > 72 `CommitLengthOver` semibold + the summary gets a dotted underline. Soft limits only — never blocks. |
| Commit button | Primary 28 pt r7, "Commit" 12.5 semibold + keycap "⌘↩" (white@0.20 plate); **disabled at 0.4** when nothing is staged or the summary is empty; "Committing…" with spinner while running. ⌘↩ works with focus in the field or in the Changes list. |
| Amend toggle | 26 × 16 switch + "Amend" 11.5; on = `SunFill` plate r6, knob track `SunText`, label `SunText`. Turning it on is **confirm-level**: card "Amend the last commit?" (`history` plate `SunText`) with the hash + subject being replaced and "The branch is N commits ahead, so nothing published changes." Cancel / **Amend** (⌘↩). Refused (toggle disabled, hint "The last commit is already pushed.") when ahead = 0 and an upstream exists. With amend on, the field is prefilled with the last message and the button reads "Amend". |
| Success | Toast only (decision of 2026-11-09): a 32 pt chip at the panel bottom, `checkmark.circle` 13 `StatusAddedText` + "Committed a9f3c1e · feat(git): branch popup" 11.5 medium, 4 s then fades. There is no line under the bar, so the commit area keeps its height, and no Undo (Amend fixes a commit). VoiceOver speaks the same text once. Field clears; Staged empties. The keyboard, when the field still has it, goes back to the view the field took it from (usually the terminal), else to the focus fallback (editor, terminal, shown sidebar tool window); a failed commit keeps it in the field (UX1-17, `CommitFocusReturnTests`, `CommitFocusReturnWindowTests`). |
| Hook failure | `commit-msg` (or any) hook non-zero: an `ErrorBannerBackground` card r8 above the field: `xmark.circle` + "commit-msg hook rejected the commit" 12 semibold; the hook's stdout+stderr verbatim in SF Mono 11 `Label` on a `ContentBackground` r5 box (max 8 lines, scrolls; `Limits.hookOutputBytes` 16 KiB); links "Edit message" (focus the field) and "Copy output". The message is **kept** in the field. Card dismisses when the next commit succeeds or on its × . |
| Other commit errors | same card with the git stderr (e.g. "nothing to commit", identity not set → "Set user.name and user.email in git config"). |

## 7. Diff view (editor tab) [yêu cầu]
Opened by clicking a Changes row; it is an `EditorTab` kind `.diff(path, side)` (ADR 0026: one view model per tab, preview rules apply, restore not persisted for diffs). Tab chip: `plus.forwardslash.minus` glyph 14 in `StatusModifiedText` when selected, title = file name, trailing "diff" tag (`AccentSoft` r4, 10 semibold `AccentText`), close ×. One diff tab per file+side; clicking a staged row shows the index diff (`git diff --cached`), an unstaged row the worktree diff, a conflicted row the working file with markers.

| Part | Spec |
|---|---|
| Diff header (32 pt under the band, hairline below) | breadcrumb path 11.5 (last crumb `Label` medium); stats SF Mono 11 "+24" `DiffAddedText` / "−2" `DiffRemovedText` semibold; optional note pill `SunFill`/`SunText` ("Conflict", "Binary", "4.2 MB", "Renamed · 96%", "Mode 100644 → 100755"); trailing: view toggle (segmented 22 pt, `TabStripBackground` track + `ChipFill` item: **Unified** default · Split) and **Stage file** / **Unstage file** chip (22 pt, `plus`/`minus` `AccentColor`). |
| Line (19 pt, SF Mono 12.5 from Settings) | 3 pt gutter bar (`DiffGutterAdded`/`DiffGutterRemoved`, clear for context) · old no. 36 pt right · new no. 36 pt right (11.5 `SecondaryLabel`) · sign column 20 pt ("+" `DiffAddedText`, "−" `DiffRemovedText`, 12.5 semibold) · code with the normal `Syntax*` colours. Added rows on `DiffAddedBackground`, removed on `DiffRemovedBackground`, context plain. |
| Word emphasis | Changed spans inside a changed line pair (one −/+ pair, diff-words by whitespace/punctuation) on `DiffAddedEmphasis` / `DiffRemovedEmphasis` r3, text in `Label` (no syntax colour inside the span — that is what the token solve assumes). |
| Hunk header (24 pt) | `DiffHunkBackground` full width, "@@ -12,7 +12,9 @@ func add(_ text: String)" SF Mono 11.5 `DiffHunkText` medium, aligned with the sign column. Hover shows **Stage hunk** / **Discard hunk…** chips (18 pt) at the trailing edge — **later** [lựa chọn thiết kế]: ships only if `git apply --cached` of the single hunk patch stays simple (no edited hunks, no partial lines); otherwise hidden. |
| Split (option) | Two columns on one vertical scroll, each with its own line-number column; removed on the left, added on the right, blank `TabStripBackground` filler rows keep pairs aligned; 1 pt `Separator` between columns; same tokens. Horizontal scroll per column. Setting remembered (`AppSettings.diffViewStyle`). |
| Cut line (unified and split) | A row whose text runs past the pane's trailing edge fades out over the last 24 pt (`EditorLayout.diffCutRowFadeWidth`) into that row's own background (context, added, removed or hunk). Only rows cut at that edge fade; a row that fits has no fade, and a row scrolled to its end loses it. The columns' overlay scrollers also flash once when a diff with a cut line first shows. Drawn only: selection, copy and find work on the full text. |
| Binary | header note "Binary"; body empty state (glyph plate 48 `photo`, "Binary file changed", "24 KB → 26 KB · no text diff is shown", chip "Open in Finder"). |
| Large file (> `Limits.maxEditableFileSize`) | note "4.2 MB"; empty state `doc.badge.ellipsis`: "Diff not shown for files over 2 MB" / "Open the file read-only, or use git diff in the terminal." chip "Open read-only". |
| Rename | header "Old.swift → Renamed.swift" (`arrow.right` 10 `StatusRenamedText`) + note "Renamed · 96%"; body = diff of the new path (empty body when 100%: "Renamed without changes"). |
| Mode change | note "Mode 100644 → 100755"; empty state `terminal`: "File mode changed" / "The file became executable. Its contents are unchanged." |
| Conflict | note "Conflict"; no sign, no emphasis. Rows in their own look (UX2-42, `git.py`): marker lines (`<<<<<<<`, `\|\|\|\|\|\|\|`, `=======`, `>>>>>>>`) on `DiffConflictMarkerBackground` with a `DiffGutterConflictMarker` bar, our side on `DiffConflictOursBackground` / `DiffGutterOurs`, their side on `DiffConflictTheirsBackground` / `DiffGutterTheirs`; a diff3 base section looks like context. Header chip reads "Mark resolved", always enabled; while the file's content still has a `<<<<<<<` region its tooltip says "3 conflicts remain in this file." and the click asks first (review B-m7, below). |
| Deleted file | all lines removed, header note "Deleted"; untracked file: all lines added, note "Untracked". |
| Empty diff | "No changes" empty state (file unchanged since the list refreshed). |
| Keyboard | ⌥↓ / ⌥↑ next / previous hunk [chưa rõ — see Q3]; ⌘↩ with a hunk focused = stage hunk (when shipped); the editor's find bar works on the diff text. In a split diff it searches both columns: matches run in reading order, top to bottom and left before right on a row; a context or hunk row counts once per column; the count and next or previous cover both columns. |
| Live | the diff tab refreshes on FSEvents / index changes (debounced `Timing.fileEventDebounce`), keeping the scroll offset. |

## 8. Motion
| Transition | Value | Reduce Motion |
|---|---|---|
| Branch button hover / pressed | 120 / 80 ms easeOut (existing `Timing.hoverIn`, `chipPress`) | instant |
| Popup appear / dismiss | 160 ms scale 0.98 → 1 + fade / 120 ms fade (`Timing.popupAppear`) | fade only |
| Progress card after | 400 ms (`Timing.gitProgressDelay`) | same |
| Row actions appear on hover | 120 ms fade | instant |
| Stage / unstage move between sections | 180 ms (`matchedGeometryEffect` on the row) | cross-fade 120 ms |
| Commit success toast | fade in 160 ms, hold 4 s (`Timing.commitToast`), fade out 300 ms | same, no slide |
| Diff tab open | as any editor tab (chip slide 180 ms) | cross-fade |

## 9. New colour tokens (13), `tokens.json` shape, rules in `tokens.py`
- `DiffAddedBackground` / `DiffRemovedBackground`: the shared status hues (`#28CD41`/`#32D74B`, `#FF3B30`/`#FF453A`) at the highest alpha ≤ 0.16 light / 0.20 dark that keeps **every** editor text (`Label`, `SecondaryLabel`, all `Syntax*`) ≥ 4.5 (HC 7.0) on the flattened band, band ≥ 1.06 vs the editor.
- `DiffAddedEmphasis` / `DiffRemovedEmphasis`: same hue, alpha ≤ 0.36 / 0.42, solved against `Label` only (text inside an emphasis span is `Label`), ≥ 1.10 vs the band.
- `DiffAddedText` / `DiffRemovedText`: `StatusAddedText` / `StatusDeletedText` moved (lightness only) until ≥ 4.5 / 7.0 on the editor, the band and the emphasis.
- `DiffGutterAdded` / `DiffGutterRemoved`: the hue moved until ≥ 3.0 on the editor (non-text).
- `DiffHunkBackground` = `AccentSoft`; `DiffHunkText` = `AccentText` moved until ≥ 4.5 / 7.0 on the hunk band.
- `CommitFieldBackground` = `CardBackground`; `CommitLengthWarn` = `SunText`, `CommitLengthOver` = `StatusDeletedText`, both moved until ≥ 4.5 / 7.0 on the field.

| Token | Kite Sky L / D | Graphite L / D | Paper L / D | Fern L / D | Dusk L / D | High Contrast L / D |
|---|---|---|---|---|---|---|
| `DiffAddedBackground` | #28CD41@0.16 / #32D74B@0.18 | #28CD41@0.16 / #32D74B@0.20 | #28CD41@0.16 / #32D74B@0.20 | #28CD41@0.16 / #32D74B@0.19 | #28CD41@0.16 / #32D74B@0.20 | #28CD41@0.16 / #32D74B@0.20 |
| `DiffAddedEmphasis` | #28CD41@0.36 / #32D74B@0.37 | #28CD41@0.36 / #32D74B@0.37 | #28CD41@0.36 / #32D74B@0.36 | #28CD41@0.36 / #32D74B@0.37 | #28CD41@0.36 / #32D74B@0.38 | #28CD41@0.36 / #32D74B@0.33 |
| `DiffRemovedBackground` | #FF3B30@0.16 / #FF453A@0.20 | same | same | same | same | same |
| `DiffRemovedEmphasis` | #FF3B30@0.36 / #FF453A@0.42 | same | same | same | same | same |
| `DiffAddedText` | #1A6A2E / #C9F6D4 | #1A6B2E / #CEF7D8 | #19682D / #B8F3C6 | #1A6A2E / #CBF6D6 | #1A6A2E / #C6F5D2 | #11471F / #F9FEFA |
| `DiffGutterAdded` | #21A936 / #32D74B | #21AA36 / #32D74B | #20A534 / #32D74B | #21A835 / #32D74B | #21A835 / #32D74B | #21AA36 / #32D74B |
| `DiffRemovedText` | #9B000F / #FFB7B4 | #9D000F / #FFB9B6 | #99000F / #FFB6B3 | #9A000F / #FFB6B3 | #9B000F / #FFB6B3 | #66000A / #FFDCDB |
| `DiffGutterRemoved` | #FF3B30 / #FF453A | same | same | same | same | same |
| `DiffHunkBackground` | #1877D2@0.12 / #4AA6F0@0.18 | #0A72E0@0.12 / #3D95F5@0.18 | #C0602A@0.14 / #E4895A@0.18 | #258A55@0.13 / #4CC38A@0.18 | #C8457A@0.12 / #F07AA8@0.18 | #0047CC@0.14 / #5CB0FF@0.22 |
| `DiffHunkText` | #1563B4 / #6DB8F5 | #0C5FBE / #60A5F5 | #9B471E / #E28F65 | #1A6F45 / #2CBE75 | #B32A5C / #E386A8 | #003BA2 / #AFCDFF |
| `CommitFieldBackground` | #F3F8FD / #1C2938 | #F5F5F7 / #28282B | #F6EFE1 / #2A221A | #EEF6F0 / #1C2B23 | #FAF0F4 / #2A1E2B | #F2F2F2 / #141414 |
| `CommitLengthWarn` | #A14A06 / #FFC56B | #975204 / #F99522 | #7B5703 / #E4A206 | #8F5704 / #F49506 | #984E04 / #F98F24 | #6F3700 / #FFC890 |
| `CommitLengthOver` | #C50013 / #FF8F8A | same | same | same | same | #81000C / #FFC2BF |

Existing tokens reused: `Status*Text` letters (M = `StatusModifiedText`), `StatusConflictedBadge` (+ destructive buttons), `ErrorBannerBackground` (hook / refusal strips), `NoticeBackground` (not used), `SunFill`/`SunText` (operation pill, amend, notes), `AccentSoft`/`AccentText` (create row, diff tag, hunk), `SelectionFill`, `PressedFill`/`HoverFill`/`ChipFill`, `CardBackground`, `PrimaryButtonFill`.

## 10. Contrast (`python3 -I docs/design/git/tokens.py`, WCAG 2.x via `docs/design/themes/wcag.py`)
**456 text/non-text pairs, 0 failures**; full table `contrast.md`. Per theme × mode: every editor text role on both bands; `Label` on both emphases; Diff*Text on editor / band / emphasis; gutter bars (non-text); hunk text and `SecondaryLabel` on the hunk band; `Label`, `SecondaryLabel`, warn / over counters and the focus ring on the commit field; `Label` and `StatusDeletedText` on `ErrorBannerBackground`; white on `StatusConflictedBadge`; `Label` on `NoticeBackground`; `StatusAddedText` on `CardBackground`.

| Theme | Light min text / non-text | Dark min text / non-text |
|---|---|---|
| Kite Sky | 4.55 (sign on removed emphasis) / 3.03 (added gutter) | 4.53 / 4.77 |
| Graphite | 4.53 / 3.06 | 4.55 / 4.77 |
| Paper | 4.54 / 3.05 | 4.54 / 5.16 |
| Fern | 4.55 / 3.05 | 4.53 / 4.86 |
| Dusk | 4.54 / 3.05 | 4.56 / 5.16 |
| High Contrast | 7.05 / 3.06 | 7.03 / 6.16 |

`python3 -I docs/design/themes/themes.py` on main: `FAILS: 0` (unchanged; the new rules are additive and must keep it so once ported).

## 11. Strings (EN / VI) — String Catalog `Workspace` (git.*) and new `Git` table
| Key | EN | VI |
|---|---|---|
| git.branch.open | Branches… | Nhánh… |
| git.branch.placeholder | Switch to or create a branch… | Chuyển hoặc tạo nhánh… |
| git.branch.section.local | Local branches | Nhánh cục bộ |
| git.branch.section.matching | Matching branches | Nhánh khớp |
| git.branch.sortedBy | by recent commit | theo commit gần nhất |
| git.branch.current | current | hiện tại |
| git.branch.create | Create branch “%@” | Tạo nhánh “%@” |
| git.branch.create.from | from %@ · ⌘↩ to create and switch | từ %@ · ⌘↩ để tạo và chuyển |
| git.branch.empty.title | No branch matches “%@” | Không có nhánh khớp “%@” |
| git.branch.empty.message | Press ↩ to create it from %@. | Nhấn ↩ để tạo từ %@. |
| git.branch.error.exists | “%@” already exists. | “%@” đã tồn tại. |
| git.branch.error.refDirectory | “%@” already exists as a directory of refs (%@). Use another name. | “%@” đã là thư mục ref (%@). Hãy dùng tên khác. |
| git.branch.error.invalid | Branch names can’t contain spaces, “..”, “~”, “^”, “:”, “?”, “*”, “[” or end with “.lock”. | Tên nhánh không được chứa khoảng trắng, “..”, “~”, “^”, “:”, “?”, “*”, “[” hoặc kết thúc bằng “.lock”. |
| git.branch.error.slash | A branch name can’t start or end with “/”. | Tên nhánh không được bắt đầu hoặc kết thúc bằng “/”. |
| git.branch.retry | Retry | Thử lại |
| git.branch.switchBlocked.operation | Finish or abort the merge first. | Hãy hoàn tất hoặc huỷ merge trước. |
| git.switch.progress.title | Switching to %@… | Đang chuyển sang %@… |
| git.switch.progress.message | Carrying %lld uncommitted changes. Terminals keep running. | Mang theo %lld thay đổi chưa commit. Terminal vẫn chạy. |
| git.switch.refused.title | Can’t switch to %@ | Không thể chuyển sang %@ |
| git.switch.refused.message | Your local changes to %lld files would be overwritten by checkout. | Thay đổi cục bộ ở %lld tệp sẽ bị ghi đè khi checkout. |
| git.switch.refused.hint | Commit or stash these changes before switching. “Stash and switch” saves them as a stash entry you can apply later. | Hãy commit hoặc stash các thay đổi này trước khi chuyển. “Stash rồi chuyển” lưu chúng thành một mục stash để áp dụng sau. |
| git.switch.stash.action | Stash and switch… | Stash rồi chuyển… |
| git.switch.stash.confirm.title | Stash %lld changes and switch to %@? | Stash %lld thay đổi rồi chuyển sang %@? |
| git.switch.stash.confirm.message | The changes are kept in a stash named “kite: switch to %@”. Nothing is discarded; apply it later from the terminal with git stash pop. | Các thay đổi được giữ trong stash “kite: switch to %@”. Không có gì bị bỏ; áp dụng lại sau bằng git stash pop trong terminal. |
| git.switch.stash.confirm.action | Stash and switch | Stash rồi chuyển |
| git.switch.stash.kept | Your changes are stashed as %@. | Thay đổi của bạn đã được stash thành %@. |
| git.changes.stageAll | Stage all | Stage tất cả |
| git.changes.unstageAll | Unstage all | Bỏ stage tất cả |
| git.changes.stage | Stage | Stage |
| git.changes.unstage | Unstage | Bỏ stage |
| git.changes.discard | Discard… | Bỏ thay đổi… |
| git.changes.markResolved | Mark resolved | Đánh dấu đã xử lý |
| git.markResolved.confirm.title | Mark resolved anyway? | Vẫn đánh dấu đã xử lý? |
| git.markResolved.confirm.message | %lld conflict regions (<<<<<<< to >>>>>>>) are still there. Git will take the content as it is. | Vẫn còn %lld vùng xung đột (<<<<<<< đến >>>>>>>). Git sẽ nhận nội dung như hiện tại. |
| git.markResolved.confirm.button | Mark Resolved | Đánh dấu đã xử lý |
| git.changes.nothingStaged | Nothing staged | Chưa stage gì |
| git.discard.title | Discard changes to %@? | Bỏ thay đổi ở %@? |
| git.discard.title.many | Discard changes to %lld files? | Bỏ thay đổi ở %lld tệp? |
| git.discard.message | %lld added and %lld removed lines in %@ will be lost. Staged changes to this file are kept. This cannot be undone. | %lld dòng thêm và %lld dòng xoá trong %@ sẽ mất. Phần đã stage của tệp này được giữ. Không thể hoàn tác. |
| git.discard.action | Discard | Bỏ |
| git.discard.untracked.title | Move %@ to the Trash? | Chuyển %@ vào Thùng rác? |
| git.discard.untracked.message | %@ is not tracked by git. It will be moved to the Trash, where you can restore it. | %@ chưa được git theo dõi. Tệp sẽ được chuyển vào Thùng rác, nơi bạn có thể khôi phục. |
| git.discard.untracked.action | Move to Trash | Chuyển vào Thùng rác |
| git.commit.placeholder | Commit message | Thông điệp commit |
| git.commit.hint | Summary, then a blank line and details | Tóm tắt, rồi một dòng trống và chi tiết |
| git.commit.counter | %lld/50 | %lld/50 |
| git.commit.action | Commit | Commit |
| git.commit.committing | Committing… | Đang commit… |
| git.commit.amend | Amend | Sửa commit cuối |
| git.commit.amending | Amending %@ | Đang sửa %@ |
| git.commit.amend.confirm.title | Amend the last commit? | Sửa commit cuối? |
| git.commit.amend.confirm.message | %@ “%@” will be replaced by a new commit with the staged changes and this message. The branch is %lld commits ahead, so nothing published changes. | %@ “%@” sẽ được thay bằng commit mới với phần đã stage và thông điệp này. Nhánh đang đi trước %lld commit nên không ảnh hưởng gì đã đẩy. |
| git.commit.amend.pushed | The last commit is already pushed. | Commit cuối đã được đẩy lên. |
| git.commit.success | Committed %@ · %@ | Đã commit %@ · %@ |
| git.commit.success.files | Committed %@ · %lld files | Đã commit %@ · %lld tệp |
| git.commit.undo | Undo | Hoàn tác |
| git.commit.hook.title | %@ hook rejected the commit | Hook %@ đã từ chối commit |
| git.commit.hook.edit | Edit message | Sửa thông điệp |
| git.commit.hook.copy | Copy output | Sao chép kết quả |
| git.commit.error.identity | Set user.name and user.email in git config. | Hãy đặt user.name và user.email trong git config. |
| git.diff.tag | diff | diff |
| git.diff.unified | Unified | Gộp |
| git.diff.split | Split | Chia đôi |
| git.diff.stageFile | Stage file | Stage tệp |
| git.diff.unstageFile | Unstage file | Bỏ stage tệp |
| git.diff.stageHunk | Stage hunk | Stage đoạn |
| git.diff.discardHunk | Discard hunk… | Bỏ đoạn… |
| git.diff.note.binary | Binary | Nhị phân |
| git.diff.note.conflict | Conflict | Xung đột |
| git.diff.note.renamed | Renamed · %lld%% | Đổi tên · %lld%% |
| git.diff.note.mode | Mode %@ → %@ | Mode %@ → %@ |
| git.diff.note.deleted | Deleted | Đã xoá |
| git.diff.note.untracked | Untracked | Chưa theo dõi |
| git.diff.binary.title | Binary file changed | Tệp nhị phân đã thay đổi |
| git.diff.binary.message | %@ → %@ · no text diff is shown | %@ → %@ · không hiển thị diff văn bản |
| git.diff.binary.action | Open in Finder | Mở trong Finder |
| git.diff.large.title | Diff not shown for files over %@ | Không hiển thị diff cho tệp lớn hơn %@ |
| git.diff.large.message | Open the file read-only, or use git diff in the terminal. | Mở tệp ở chế độ chỉ đọc, hoặc dùng git diff trong terminal. |
| git.diff.large.action | Open read-only | Mở chỉ đọc |
| git.diff.mode.title | File mode changed | Mode tệp đã thay đổi |
| git.diff.mode.message | The file became executable. Its contents are unchanged. | Tệp đã trở thành thực thi được. Nội dung không đổi. |
| git.diff.renamedOnly | Renamed without changes | Đổi tên, không thay đổi nội dung |
| git.diff.empty | No changes | Không có thay đổi |
| git.menu.title | Git | Git |
| git.relative.minutes | %lld min ago | %lld phút trước |
| git.relative.hours | %lld h ago | %lld giờ trước |
| git.relative.yesterday | Yesterday | Hôm qua |
| git.relative.days | %lld days ago | %lld ngày trước |
| git.relative.lastWeek | Last week | Tuần trước |

Existing keys reused: `git.head.detached`, `git.head.unborn`, `git.operation.merging`, `git.operation.rebasing`, `git.notARepository.title`, `git.section.staged/unstaged/untracked/conflicted`, `git.badge.*`, `git.clean.*`.

## 12. SF Symbols (Lucide stand-ins in the mocks)
| Use | SF Symbol | pt |
|---|---|---|
| Branch button / rows / popup field | `arrow.triangle.branch` | 11 / 13 / 15 |
| Detached HEAD | `smallcircle.filled.circle` | 11 |
| Not a repo | `folder` | 11 |
| Chevron on the button | `chevron.down` | 9 |
| Current branch | `checkmark` | 13 |
| Create row | `plus` | 13 |
| Validation / refusal | `exclamationmark.circle` | 12 / 17 |
| Progress | `arrow.triangle.2.circlepath` (spinning) | 17 |
| Stash | `archivebox` | 17 |
| Discard (row + dialog) | `arrow.uturn.backward` / `trash` | 13 / 17 |
| Stage / unstage | `plus` / `minus` | 13 |
| Mark resolved | `checkmark` | 13 |
| Conflict badge | text "!" on `StatusConflictedBadge` | 10.5 bold |
| Amend | `clock.arrow.circlepath` | 11 / 17 |
| Success | `checkmark.circle` | 13 |
| Hook failure | `xmark.circle` | 13 |
| Diff tab glyph | `plus.forwardslash.minus` | 14 |
| Rename arrow | `arrow.right` | 10 |
| Binary / large / mode states | `photo` / `doc.badge.ellipsis` / `terminal` | 22 |
| Hunk actions | `plus`, `arrow.uturn.backward` | 10 |

## 13. Self-critique (two rounds)
Round 1 (`review/before-G05…` → `review/r1-*`): 1. Row paths wrapped to two lines and overlapped the row actions → paths clipped in a fixed-height wrapper. 2. Dark G06 amend hint overlapped the toggle (field too short for a body) → field 104 pt when a body exists. 3. Fern G08 view toggle had both segments as chips → only the selected one. 4. Popup anchored at y 74 covered the branch button → anchored 8 pt under it (y 96) so the open-state chip stays visible. 5. Match highlight had a gap inside the name → gap 0.
Round 2 (`review/r1-G09…` → `review/after-G09…`): 6. Split-view columns overflowed into each other → clipped columns and filler rows. 7. Hunk header wrapped onto three lines next to the action chips → single-line text, clipped. 8. Missing Lucide `file-warning` → `file-x` (SF `doc.badge.ellipsis` in the spec).
Known mock limits: fonts/icons are stand-ins; the Pen file needs the user's ⌘S; the scrim in the popup screens is `Scrim`.

## 14. Questions for the user [chưa rõ]
1. **Diff default for a staged row:** show the index diff (what will be committed — proposed) or the whole file diff vs HEAD?
2. **Commit toast "Undo":** keep it (a `git reset --soft HEAD~1` within 4 s, only when nothing else ran) or drop it to keep the commit path strictly non-destructive?
3. **Hunk navigation keys:** ⌥↓ / ⌥↑ (free in both presets) or IntelliJ's F7 / ⇧F7 under the JetBrains preset only?
