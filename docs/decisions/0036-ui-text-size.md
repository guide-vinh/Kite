# 0036 — UI text size: one setting, one scale through the token layer
- **Status:** Accepted (pending Supervisor review of step 28; Q1 and Q2 open)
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
- **Not scaled:**
  - hairlines and stroke widths;
  - corner radii, shadows, focus-ring widths;
  - window traffic-light insets and the split-divider hit width;
  - widths and heights the user resizes and that are stored in settings (sidebar width, bottom panel height);
  - the terminal grid, the editor text and gutter, and Find in Files' preview code text (it is editor text);
  - UI that the system draws: the menu bar, context menus, alerts, tooltips, `NSOpenPanel`.

## Open questions (Supervisor)
- **Q1:** the default is Medium, pixel-identical to the renders before this step. Large becomes the default only if
  the user later asks for it.
- **Q2:** the Sidebar text size is kept and composes with the UI text size. The alternative is to fold it into the
  new setting and remove its row.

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
