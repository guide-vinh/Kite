import CoreKit
import Foundation

/// Where HEAD is ("main", "Detached at 1a2b3c4", "main — No commits yet"), the non-zero ahead/behind counts ("↑2 ↓1",
/// "↑2", "↓1"; none in sync) and the spoken description ("Branch main, 2 ahead, 1 behind"); read by the sidebar
/// header's branch line (`SidebarBranchLine`) and the project rail. `nil` when there is no repository or no branch
/// information yet.
struct BranchAccessory: Sendable, Equatable {
    /// The HEAD text (middle-truncated by the view).
    let head: String
    /// "↑2 ↓1", "↑2" or "↓1"; `nil` without an upstream or in sync with it.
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
        accessibilityLabel = Self.spokenCounts(aheadBehind, head: spokenHead, bundle: bundle, locale: locale)
    }

    /// "Branch main, 2 ahead, 1 behind", "…, 2 ahead", "…, 1 behind"; in sync, the head alone, as without an upstream.
    private static func spokenCounts(
        _ aheadBehind: GitAheadBehind, head: String, bundle: Bundle, locale: Locale
    ) -> String {
        let ahead = CountFormatting.text(aheadBehind.ahead, locale: locale)
        let behind = CountFormatting.text(aheadBehind.behind, locale: locale)
        switch (aheadBehind.ahead > 0, aheadBehind.behind > 0) {
        case (true, true):
            return String(
                localized: "branchAccessory.accessibility.withCounts",
                defaultValue: "\(head), \(ahead) ahead, \(behind) behind",
                table: "Workspace", bundle: bundle, locale: locale
            )
        case (true, false):
            return String(
                localized: "branchAccessory.accessibility.ahead", defaultValue: "\(head), \(ahead) ahead",
                table: "Workspace", bundle: bundle, locale: locale
            )
        case (false, true):
            return String(
                localized: "branchAccessory.accessibility.behind", defaultValue: "\(head), \(behind) behind",
                table: "Workspace", bundle: bundle, locale: locale
            )
        case (false, false):
            return head
        }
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
