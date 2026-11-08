# 0036 — UI text size: one setting, one scale through the token layer
- **Status:** Accepted (pending Supervisor review of step 28; Q1 and Q2 answered)
- **Date:** 2026-11-06
- **Number:** the next free number at the time of writing; the Lead renumbers it if T16 takes 0036 first.

## Context
- The user asked whether the font size could be increased and chose **the whole UI**
  (2026-11-06).
- Fonts and sizes already go through one token layer: `TypeRamp`, `Typography`, `SidebarTypography` and `Layout`.
- The terminal grid and the editor text have their own size settings and ⌘+ / ⌘− (ADR 0028). They stay separate.

## Decision
- **One typed setting.** `AppSettings.uiTextSize` (`appearance.textSize`) is a `UITextSize`: Small, Medium, Large or
  Extra Large. The default is Medium. An unknown stored value reads as the default. Settings > Appearance > Text
  shows it as the first row, a four-option segmented control.
- **One scale.** `UIScale` holds the factor. Its factors are 0.9, 1.0, 1.15 and 1.3. They are named constants in
  `TextScale`, the only place these numbers appear.
  - `UIScale` is the only code that multiplies by the factor.
  - `AppThemeModifier` puts it in the environment (`\.uiScale`) for every scene: Welcome, project windows and
    Settings. The default is Medium.
  - Changing the setting re-renders every window in place. View identity does not change, so terminal views stay.
- **Rounding.**
  - Text sizes round to the nearest 0.5 pt, ties up, with a 10 pt floor. A base that is already under 10 pt is never
    enlarged by the floor.
  - **Tier rule (step 30, 2026-11-08).** The `TypeRamp` tiers stay distinct: walking the ramp upward, a tier that lands
    on or below the tier under it goes one `fontStep` above it, and a size between two tiers is never under the lower
    one, so `textSize` never decreases as the base rises. It works for any factor; only Small collides, so Small's
    ramp is now caption 10, secondary 10.5, hint 11, small 11.5, tab 12, body 12.5, compactTitle 13, paneTitle 13.5,
    field 15.5, display 27. Large and Extra Large did not change. A key cap's text is one point below the resolved
    hint at every size (`Typography.keyCapHintOffset`), floored by the normal rule.
  - Lengths round to whole points, ties up.
  - At factor 1.0 every value comes back unchanged, with no rounding, so Medium is today's look.
  - The rounding is plain binary floating point. For example, 50 × 1.15 is 57.4999… and gives 57. The brief's table
    was computed this way and the tests check every cell.
- **Token types.**
  - `FontToken` describes a font by its Medium size and traits. There are three kinds:
    - plain text;
    - a SwiftUI text style, which resolves at Medium to exactly the original `Font.body` / `Font.callout` /
      `Font.headline.weight(.semibold)` / `Font.caption.bold()`;
    - an SF Symbol glyph, whose size is an icon length and scales by the length rule.
  - Every `Layout` token that should scale changes type from `CGFloat` to `ScalableLength`. The literal stays the
    same, so the compiler finds every use.
  - Views read `@Environment(\.uiScale)` and call `scale.length(_:)` and `.uiFont(_:)`.
- **Composition with the sidebar text size (Q2).** The step-22 Sidebar text size stays. Its token set is scaled by
  the UI scale: `SidebarTypography.tokens(for:scale:)`. Medium × Medium is the original set.
- **Window minimums (round B).** The project window's minimum size (`windowMinWidth` × `windowMinHeight`), the rail's
  width and the minimum it adds when expanded (`ProjectRailViewModel.windowMinWidth(at:)`), the Find in Files card
  (`FindPopupGeometry.cardSize(in:scale:)`), and the Welcome and Settings window sizes follow the scale. The main
  area's minimum height is computed from its parts: `Layout.mainAreaMinHeight(at:)` is the scaled tab band, path bar
  and two banner heights plus 16 pt of unscaled gutters and hairlines (Medium 144, Extra Large 183). The split view
  gets the scale from its representable (`WorkspaceSplitCoordinator.update(scale:)`) and re-applies the stored panel
  height only when the scale changes. A scene's `.defaultSize` has no environment, so it stays the Medium size; the
  Welcome window is `.contentSize`, so its scaled content frame sets the real size.
- **AppKit-hosted views (round B).** `QuickOpenField` reads `context.environment.uiScale` in `updateNSView` and sets
  its `NSTextField` font only when the scale changed. The split views and the panels' `NSHostingView`s carry the
  SwiftUI environment, so their SwiftUI content follows like any other view.
- **Not scaled:**
  - hairlines and stroke widths (also the accent bars and insertion lines, the badge rings);
  - corner radii, shadows, focus-ring widths, fades' minimum-scale factors and other ratios;
  - window traffic-light insets, the title-bar row, the split-divider hit width and the shell's panel gutters;
  - the popups' distances from the window edges (`popupTopFromWindowTop`, `findPopupWindowMargin`,
    `findPopupVerticalWindowMargin`): they keep the card inside the window, not its content;
  - widths and heights the user resizes and that are stored in settings (the stored sidebar width, bottom panel
    height) and the maximum sidebar width (the bottom panel's limits too). The default sidebar width and its minimum
    do follow the scale (see below);
  - the terminal grid, the editor text and gutter, Find in Files' preview code text and its gutter spacing and line
    padding (they are editor text), and the Settings terminal preview's text, padding and line spacing (it is the
    terminal font);
  - UI that the system draws: the menu bar, context menus, alerts, tooltips, `NSOpenPanel`, and the standard AppKit
    controls SwiftUI hosts (pop-up `Picker`s, `Stepper`s, rounded-border text fields).

## Supervisor answers (2026-11-06)
- **Q1:** the default is Medium, pixel-identical to the renders before this step. Large becomes the default only if
  the user later asks for it.
- **Q2:** the Sidebar text size is kept and composes with the UI text size, with no migration. In Settings >
  Appearance > Text, "Text size" comes first and the sidebar row second; the sidebar row is labelled
  "Sidebar text size (relative)" / "Cỡ chữ thanh bên (tương đối)" (round B). The alternative, folding it into the new
  setting and removing its row, was not chosen.
- **Q3 (known limit):** standard AppKit controls (pickers, steppers, rounded-border text fields in Settings and the
  name sheet) stay at the system size at every text size in this step. Follow-up option: `.controlSize(.large)` at
  Large and Extra Large.

## Step 30 additions (2026-11-08)
- **Default sidebar width.** `Layout.sidebarDefaultWidth` (260) is the Medium value. The default at a text size is the
  scaled value, clamped to the scaled minimum and `sidebarMaxWidth`: Small 234, Medium 260, Large 299, Extra Large 338.
  `WorkspaceLayoutViewModel` writes the sidebar key only after a real drag, so the scaled default never reaches the
  store. A stored value other than 260 is the user's width and wins at every size; a stored 260 (written by the old
  behaviour on every close, without the user choosing it), or no value, follows the scale; the stored key is never
  migrated or rewritten. A drag back to exactly 260 is the one case that returns to following the scale.
- **Scaled minimum.** `Layout.sidebarMinimumWidth(at:)` follows the scale upward only: 220 at Small and Medium, 253 at
  Large, 286 at Extra Large (it does not shrink at Small, where the text is only about 4% smaller). A stored width under
  it shows clamped and is never rewritten.
- **Settings tab chips.** `Layout.settingsTabChipWidth(at:)` is the larger of the scaled width and
  `Layout.settingsTabMinWidth` (72, unscaled): only Small changes (68 to 72).
- **Find in Files glob fields.** `Layout.findPopupGlobMinWidth` is the narrowest a glob field may be and still show
  `*Tests.swift`; below it the disclosure drops its label (`FindPopupFilterRow`), and the accessibility label stays.
- **Navigator chips.** `SidebarNavigatorView` keeps the regular row wherever it fits (`ViewThatFits`), so Medium does
  not move; a row that would be cut tightens the count badge (`Layout.countBadgeCompactPadding`).

## Alternatives rejected
- **`scaleEffect` on the window content.** It would also scale the terminal and the editor, and it blurs text.
- **SwiftUI `dynamicTypeSize`.** On macOS, fixed-size fonts (`Font.system(size:)`) do not follow it, and most of
  Kite's type is fixed-size.
- **A global mutable scale** (a static read by the tokens). This is forbidden by CLAUDE.md §3, which allows no global
  mutable state. It would also not re-render the views.

## Consequences
- Every new UI size must be a `FontToken` or a `ScalableLength`, or have a reason in the list above for staying a
  `CGFloat`.
- Step 28 is done in rounds:
  - Round A: the foundation, plus the sidebar, tabs, navigator and breadcrumb.
  - Round B: popups, the rail, Welcome, Settings, window minimums and AppKit-hosted views.
  - Round C: the evidence.
