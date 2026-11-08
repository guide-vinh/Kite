import CoreGraphics

/// The Floating Glass type ramp (`docs/design/floating-glass/spec.md` §6): SF Pro 10.5 / 11 / 11.5 / 12 / 12.5 / 13 /
/// 14 / 15 / 17 / 30. Every UI text size in `Typography` is one of these steps (glyph sizes are icon sizes, §7). Sizes
/// are for the Medium sidebar setting; `SidebarTypography` shifts the sidebar's rows and tabs ±1 / ±2 pt.
/// At the Small text size, the tier rule (ADR 0036, 2026-11-08) resolves them to 10 / 10.5 / 11 / 11.5 / 12 / 12.5 /
/// 13 / 13.5 / 15.5 / 27, so the tiers stay distinct.
enum TypeRamp {
    /// Key caps and count badges.
    static let caption: CGFloat = 10.5
    /// Secondary lines: branch lines, section headers, status letters, paths, the version line, Settings tab labels.
    static let secondary: CGFloat = 11
    /// Breadcrumb crumbs, key cap hints, popup subtitles, Settings segmented items.
    static let hint: CGFloat = 11.5
    /// Terminal pills; Get Info keys.
    static let small: CGFloat = 12
    /// Editor tabs, navigator chips, buttons, empty-state sentences.
    static let tab: CGFloat = 12.5
    /// Rows, project names, the Welcome tagline and button.
    static let body: CGFloat = 13
    /// The compact empty-state title.
    static let compactTitle: CGFloat = 14
    /// The pane empty-state title.
    static let paneTitle: CGFloat = 15
    /// The popup search field.
    static let field: CGFloat = 17
    /// The Welcome title.
    static let display: CGFloat = 30

    /// Every tier, smallest first. `UIScale` walks it to keep the tiers distinct at every text size (ADR 0036).
    static let tiers: [CGFloat] = [
        caption, secondary, hint, small, tab, body, compactTitle, paneTitle, field, display,
    ]
}
