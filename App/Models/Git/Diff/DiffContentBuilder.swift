import CoreKit
import EditorKit
import Foundation

/// Decides what a diff tab shows from what the services returned (pure).
///
/// Large: the file exceeds `Limits.maxEditableFileSize`, even when the patch is small, or the service said `.tooLarge`
/// (then the title says only that the diff is too large unless the file really is over the limit). A diff without
/// hunks is never "large": it is a rename, a mode change or an empty file, whatever the file's size.
enum DiffContentBuilder {
    static func content(
        result: GitDiffResult,
        sizes: GitDiffSizes,
        side: DiffTabSide,
        fileName: String,
        originalPath: GitRepositoryPath?
    ) -> DiffContent {
        let size = max(sizes.new ?? 0, sizes.old ?? 0)
        let exceedsLimit = size > Limits.maxEditableFileSize
        switch result {
        case .noChanges:
            return DiffContent(body: .noChanges)
        case .unmerged:
            return DiffContent(body: .noConflictMarkers, notes: [.conflict]) // `DiffTabLoader` reads the file instead.
        case .tooLarge:
            return large(exceedsLimit: exceedsLimit, size: size)
        case let .diff(diff):
            if exceedsLimit, !diff.hunks.isEmpty || diff.isBinary {
                return large(exceedsLimit: true, size: size)
            }
            return content(
                of: diff, sizes: sizes, side: side, fileName: fileName,
                originalPath: originalPath?.displayString
            )
        }
    }

    /// A conflicted working file (`ConflictDiffBuilder`): markers, ours and theirs each in their own look, and the
    /// number of regions left, which keeps Mark resolved disabled (UX2-42).
    static func conflict(text: String, fileName: String) -> DiffContent {
        let firstLine = text.prefix { $0 != "\n" }
        let language = SyntaxLanguage.detect(fileName: fileName, firstLine: String(firstLine))
        guard let document = ConflictDiffBuilder.document(text: text, language: language) else {
            return DiffContent(body: .noConflictMarkers, notes: [.conflict])
        }
        var content = DiffContent(body: .lines(document), notes: [.conflict], stats: document.stats)
        content.remainingConflicts = ConflictDiffBuilder.regionCount(text: text)
        return content
    }

    static func large(exceedsLimit: Bool, size: Int64) -> DiffContent {
        DiffContent(body: .large(exceedsFileLimit: exceedsLimit), notes: exceedsLimit ? [.size(size)] : [])
    }

    private static func content(
        of diff: GitFileDiff,
        sizes: GitDiffSizes,
        side: DiffTabSide,
        fileName: String,
        originalPath: String?
    ) -> DiffContent {
        var content = DiffContent(body: .noChanges, notes: notes(of: diff, side: side))
        if diff.change == .renamed || diff.change == .copied {
            content.renamedFrom = originalPath
        }
        if diff.isBinary {
            content.body = .binary(old: sizes.old, new: sizes.new)
            content.notes.insert(.binary, at: 0)
        } else if !diff.hunks.isEmpty {
            let document = document(hunks: diff.hunks, fileName: fileName)
            content.body = .lines(document)
            content.stats = document.stats
            content.fileDiff = diff
        } else {
            content.body = emptyBody(of: diff)
        }
        return content
    }

    private static func emptyBody(of diff: GitFileDiff) -> DiffBody {
        if diff.change == .renamed || diff.change == .copied {
            return .renamedOnly
        }
        if let change = modeChange(of: diff) {
            return .modeChanged(DiffModeChange(old: change.old, new: change.new))
        }
        return diff.change == .added || diff.change == .deleted ? .emptyFile : .noChanges
    }

    private static func notes(of diff: GitFileDiff, side: DiffTabSide) -> [DiffNote] {
        var notes: [DiffNote] = []
        if let similarity = diff.similarity, diff.change == .renamed || diff.change == .copied {
            notes.append(.renamed(similarity: similarity))
        }
        if let change = modeChange(of: diff) {
            notes.append(.mode(old: change.old, new: change.new))
        }
        if diff.change == .deleted {
            notes.append(.deleted)
        }
        if side == .untracked {
            notes.append(.untracked)
        }
        return notes
    }

    /// Both modes, when they differ (an added or deleted file has one).
    private static func modeChange(of diff: GitFileDiff) -> (old: String, new: String)? {
        guard diff.change != .added, diff.change != .deleted,
              let old = diff.oldMode, let new = diff.newMode, old != new
        else { return nil }
        return (old, new)
    }

    private static func document(hunks: [GitDiffHunk], fileName: String) -> DiffDocument {
        let first = hunks.first.flatMap { $0.newStart <= 1 ? $0.lines.first?.text : nil }
        return DiffRowBuilder.document(
            hunks: hunks, language: SyntaxLanguage.detect(fileName: fileName, firstLine: first)
        )
    }
}
