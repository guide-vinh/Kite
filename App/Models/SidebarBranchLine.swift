import CoreKit
import Foundation

/// What the branch button under the project name shows (git spec §1): a branch in `AccentText` after its glyph, a
/// detached or unborn HEAD in `SecondaryLabel`, then the non-zero counts ("↑2 ↓1", "↑2", "↓1") in `SecondaryLabel`
/// and the merge / rebase sun pill; or "Not a git repository" after a folder glyph, which is not a button. `nil` while
/// the status is not known yet (the line stays empty). Pure; built from the git panel's state.
struct SidebarBranchLine: Sendable, Equatable {
    /// The leading glyph (`SymbolName`).
    let symbolName: String
    /// "main", "Detached at 1a2b3c4", "main — No commits yet", "Not a git repository".
    let title: String
    /// What stands alone when the phrase in `title` has gone.
    let titleParts: BranchLineTitle
    /// What the line gives up, in order.
    let fits: [BranchLineFit]
    /// The title is a branch (`AccentText`); otherwise a sentence (`SecondaryLabel`).
    let isAccented: Bool
    /// The line opens the branch popup; `false`: the not-a-repository text, which is no button.
    let isInteractive: Bool
    /// "↑2 ↓1", "↑2" or "↓1"; `nil` without an upstream or in sync with it.
    let counts: String?
    /// The sun pill: "Merging" / "Rebasing", or `nil`.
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
                titleParts: BranchLineTitle(name: title),
                fits: BranchLineFit.branchSteps,
                isAccented: false,
                isInteractive: false,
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
                symbolName: Self.symbolName(presentation.head), title: accessory.head,
                titleParts: Self.titleParts(accessory.head, head: presentation.head),
                fits: Self.fits(presentation.head),
                isAccented: Self.isBranch(presentation.head), isInteractive: true,
                counts: Self.counts(accessory, head: presentation.head), operation: operation,
                accessibilityLabel: spoken ?? accessory.accessibilityLabel
            )
        case .waitingForEnvironment, .loading, .unavailable:
            return nil
        }
    }

    private init(
        symbolName: String,
        title: String,
        titleParts: BranchLineTitle,
        fits: [BranchLineFit],
        isAccented: Bool,
        isInteractive: Bool,
        counts: String?,
        operation: String?,
        accessibilityLabel: String
    ) {
        self.symbolName = symbolName
        self.title = title
        self.titleParts = titleParts
        self.fits = fits
        self.isAccented = isAccented
        self.isInteractive = isInteractive
        self.counts = counts
        self.operation = operation
        self.accessibilityLabel = accessibilityLabel
    }

    private static func titleParts(_ title: String, head: GitHeadDisplay) -> BranchLineTitle {
        switch head {
        case let .detached(shortID): BranchLineTitle(hash: shortID)
        case let .unborn(name): BranchLineTitle(name: name)
        case .branch, .unknown: BranchLineTitle(name: title)
        }
    }

    private static func fits(_ head: GitHeadDisplay) -> [BranchLineFit] {
        switch head {
        case .detached: BranchLineFit.detachedSteps
        case .unborn: BranchLineFit.unbornSteps
        case .branch, .unknown: BranchLineFit.branchSteps
        }
    }

    private static func isBranch(_ head: GitHeadDisplay) -> Bool {
        if case .branch = head {
            return true
        }
        return false
    }

    /// A detached HEAD has no ↑↓ (git spec §1).
    private static func counts(_ accessory: BranchAccessory, head: GitHeadDisplay) -> String? {
        if case .detached = head {
            return nil
        }
        return accessory.counts
    }

    /// The branch glyph, or the detached-HEAD glyph.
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
