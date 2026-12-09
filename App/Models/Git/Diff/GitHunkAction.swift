import CoreKit
import Foundation

/// A hunk header's action in the diff tab (HUNKS, ADR 2026-12-05 hunk-staging). Pure.
enum GitHunkAction: Sendable, Equatable, CaseIterable, Identifiable {
    case stage
    case unstage
    /// Asks first (`GitHunkDiscardRequest`).
    case discard

    var id: Self {
        self
    }

    /// The actions a hunk of `file` offers on `side`, in the header's order (Discard before Stage, as the Changes
    /// row's actions). None for a conflicted or session side, a binary file or a type change; no Discard for a new
    /// (intent-to-add) file, whose one hunk is the whole file.
    static func actions(side: DiffTabSide, file: GitFileDiff?) -> [Self] {
        guard let file, !file.isBinary, file.change != .typeChanged, !file.hunks.isEmpty else {
            return []
        }
        switch side {
        case .unstaged: return file.change == .added ? [.stage] : [.discard, .stage]
        case .untracked: return [.stage]
        case .staged: return [.unstage]
        case .conflicted, .session: return []
        }
    }

    /// The chip's title, tooltip and VoiceOver label, in `locale`'s language.
    func title(locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        return switch self {
        case .stage: String(localized: "git.hunk.stage", table: "Git", bundle: bundle, locale: locale)
        case .unstage: String(localized: "git.hunk.unstage", table: "Git", bundle: bundle, locale: locale)
        case .discard: String(localized: "git.hunk.discard", table: "Git", bundle: bundle, locale: locale)
        }
    }

    var symbol: String {
        switch self {
        case .stage: SymbolName.changeStage
        case .unstage: SymbolName.changeUnstage
        case .discard: SymbolName.changeDiscard
        }
    }

    /// The step a failure names in the error banner.
    var failureStep: BranchGitStep {
        switch self {
        case .stage: .staging
        case .unstage: .unstaging
        case .discard: .discarding
        }
    }
}
