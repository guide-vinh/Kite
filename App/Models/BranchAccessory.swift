import Foundation

/// Where HEAD is ("main", "Detached at 1a2b3c4", "main — No commits yet"), the ahead/behind counts ("↑2 ↓1", never
/// dropped) and the spoken description ("Branch main, 2 ahead, 1 behind"); read by the sidebar header's branch line
/// (`SidebarBranchLine`) and the project rail. `nil` when there is no repository or no branch information yet.
struct BranchAccessory: Sendable, Equatable {
    /// The HEAD text (middle-truncated by the view).
    let head: String
    /// "↑2 ↓1", or `nil` without an upstream.
    let counts: String?
    /// Accessibility label and tooltip.
    let accessibilityLabel: String

    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the counts.
    init?(state: GitPanelState, bundle: Bundle = .main, locale: Locale = .current) {
        guard case let .ready(presentation) = state, presentation.head != .unknown else {
            return nil
        }
        head = presentation.head.title(bundle: bundle, locale: locale)
        let spokenHead = Self.spokenHead(presentation.head, title: head, bundle: bundle, locale: locale)
        guard let aheadBehind = presentation.aheadBehind else {
            counts = nil
            accessibilityLabel = spokenHead
            return
        }
        counts = AheadBehindText.text(aheadBehind, bundle: bundle, locale: locale)
        let ahead = CountFormatting.text(aheadBehind.ahead, locale: locale)
        let behind = CountFormatting.text(aheadBehind.behind, locale: locale)
        accessibilityLabel = String(
            localized: "branchAccessory.accessibility.withCounts",
            defaultValue: "\(spokenHead), \(ahead) ahead, \(behind) behind",
            table: "Workspace",
            bundle: bundle,
            locale: locale
        )
    }

    /// "Branch main" on a branch; the HEAD title itself when detached or unborn (it already says what it is).
    private static func spokenHead(_ head: GitHeadDisplay, title: String, bundle: Bundle, locale: Locale) -> String {
        guard case let .branch(name) = head else {
            return title
        }
        return String(
            localized: "branchAccessory.accessibility.branch",
            defaultValue: "Branch \(name)",
            table: "Workspace",
            bundle: bundle,
            locale: locale
        )
    }
}
