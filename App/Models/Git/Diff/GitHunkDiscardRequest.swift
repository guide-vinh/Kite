import CoreKit
import Foundation

/// The hunk the discard card asks about (HUNKS): what git needs, and what the card shows. Pure.
struct GitHunkDiscardRequest: Sendable, Equatable {
    let selection: GitHunkSelection
    /// The file's name, for the sentence.
    let fileName: String

    var hunk: GitDiffHunk {
        selection.hunk
    }

    /// The hunk's lines in the worktree file (its new side), first and last; one line for a pure deletion.
    var lines: ClosedRange<Int> {
        let first = max(hunk.newStart, 1)
        return first ... first + max(hunk.newCount, 1) - 1
    }

    func title(locale: Locale) -> String {
        String(
            localized: "git.hunk.discard.title",
            table: "Git",
            bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )
    }

    func message(locale: Locale) -> String {
        String(
            localized: "git.hunk.discard.message \(lines.lowerBound) \(lines.upperBound) \(fileName)",
            table: "Git", bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
    }

    func action(locale: Locale) -> String {
        String(
            localized: "git.hunk.discard.action",
            table: "Git",
            bundle: LocalizedBundle.bundle(for: locale),
            locale: locale
        )
    }
}
