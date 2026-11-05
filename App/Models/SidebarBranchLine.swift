import CoreKit
import Foundation

/// The sidebar header's second line, under the project name (Floating Glass spec §2, handoff 6): where HEAD is, in
/// `AccentText` after the branch glyph, then "↑2 ↓1" and the merge / rebase in progress in `SecondaryLabel`; or
/// "Not a git repository" after a folder glyph. `nil` while the status is not known yet (the line stays empty).
/// Pure; built from the git panel's state.
struct SidebarBranchLine: Sendable, Equatable {
    /// The leading glyph (`SymbolName`).
    let symbolName: String
    /// "main", "Detached at 1a2b3c4", "main — No commits yet", "Not a git repository".
    let title: String
    /// The title is a HEAD (`AccentText`); `false`: the not-a-repository text (`SecondaryLabel`).
    let isHead: Bool
    /// "↑2 ↓1", or `nil` without an upstream.
    let counts: String?
    /// "Merge in progress" / "Rebase in progress", or `nil`.
    let operation: String?
    /// The whole line, spoken; also the tooltip.
    let accessibilityLabel: String

    /// `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the counts.
    init?(state: GitPanelState, bundle: Bundle = .main, locale: Locale = .current) {
        switch state {
        case .notARepository:
            let title = String(
                localized: "git.notARepository.title",
                table: "Workspace",
                bundle: bundle,
                locale: locale
            )
            self.init(
                symbolName: SymbolName.branchLineNotARepository,
                title: title,
                isHead: false,
                counts: nil,
                operation: nil,
                accessibilityLabel: title
            )
        case let .ready(presentation):
            guard let accessory = BranchAccessory(state: state, bundle: bundle, locale: locale) else {
                return nil
            }
            let operation = Self.operationText(presentation.operation, bundle: bundle, locale: locale)
            let spoken = operation.map {
                String(
                    localized: "sidebar.branchLine.accessibility.withOperation",
                    defaultValue: "\(accessory.accessibilityLabel), \($0)",
                    table: "Workspace",
                    bundle: bundle,
                    locale: locale
                )
            }
            self.init(
                symbolName: Self.symbolName(presentation.head), title: accessory.head, isHead: true,
                counts: accessory.counts, operation: operation,
                accessibilityLabel: spoken ?? accessory.accessibilityLabel
            )
        case .waitingForEnvironment, .loading, .unavailable:
            return nil
        }
    }

    private init(
        symbolName: String, title: String, isHead: Bool, counts: String?, operation: String?, accessibilityLabel: String
    ) {
        self.symbolName = symbolName
        self.title = title
        self.isHead = isHead
        self.counts = counts
        self.operation = operation
        self.accessibilityLabel = accessibilityLabel
    }

    /// The branch glyph, or the detached-HEAD glyph the Changes header uses.
    private static func symbolName(_ head: GitHeadDisplay) -> String {
        if case .detached = head {
            return SymbolName.detachedHead
        }
        return SymbolName.branch
    }

    private static func operationText(_ operation: GitOperation, bundle: Bundle, locale: Locale) -> String? {
        switch operation {
        case .none: nil
        case .merging: String(localized: "git.operation.merging", table: "Workspace", bundle: bundle, locale: locale)
        case .rebasing: String(localized: "git.operation.rebasing", table: "Workspace", bundle: bundle, locale: locale)
        }
    }
}
