import CoreKit
import Foundation

/// Mark resolved (review B-m7): one rule for the diff header's chip and the Changes row. Git takes the file on disk, so
/// a file open with unsaved edits is asked about first (Save / Don't Save / Cancel, review C-m5); then the files are
/// read, off the main thread; with no conflict region left the operation is queued at once, otherwise
/// `markResolvedQuestion` asks. Only files git lists as conflicted are read (CLAUDE.md §6: the row action never reads
/// another file, a `.env` say), their text is never logged, and a count that ends while the project is hidden (⌥⌘N to
/// another project of the window) asks nothing.
extension GitChangesViewModel {
    /// The chip and the row: the files are read off the main thread, after the count before it.
    func markResolved(_ paths: [GitRepositoryPath]) {
        let previous = markResolvedCheck
        markResolvedCheck = Task { [weak self] in
            await previous?.value // One click after another, in order.
            await self?.requestMarkResolved(paths)
        }
    }

    /// Asks about unsaved edits, counts the regions left, then marks or asks. Returns when that is decided (tests
    /// await it).
    func requestMarkResolved(_ requested: [GitRepositoryPath]) async {
        let paths = conflicted(requested)
        guard let root = presentation?.repositoryRoot, !paths.isEmpty else {
            forgetChipMove()
            return
        }
        let urls = paths.compactMap { Self.url(of: $0, in: root) }
        guard await confirmMarkingResolved?(urls) ?? true else {
            forgetChipMove() // Cancel, or a save failed (the banner shows it): nothing is marked.
            return
        }
        let remaining = await conflictRegions(in: urls)
        guard remaining > 0 else {
            enqueue(.markResolved(paths))
            return
        }
        guard isProjectShown?() ?? true else {
            logger.info("Dropped the Mark resolved question of a hidden project")
            forgetChipMove()
            return
        }
        markResolvedQuestion = GitMarkResolvedQuestion(paths: paths, remaining: remaining)
    }

    /// "Mark Resolved": the question's files are marked as they are.
    func confirmMarkResolved(_ question: GitMarkResolvedQuestion) {
        markResolvedQuestion = nil
        enqueue(.markResolved(question.paths))
    }

    /// Cancel, Esc or a dismissal: nothing is marked, and a chip's file keeps its row.
    func cancelMarkResolved() {
        markResolvedQuestion = nil
        forgetChipMove()
    }

    /// The paths the shown status lists as conflicted, in the order asked.
    private func conflicted(_ paths: [GitRepositoryPath]) -> [GitRepositoryPath] {
        let listed = Set((presentation?.rows(in: .conflicted) ?? []).map(\.repositoryPath))
        return paths.filter(listed.contains)
    }

    private func conflictRegions(in urls: [URL]) async -> Int {
        guard let countConflicts else {
            return 0
        }
        var total = 0
        for url in urls {
            total += await countConflicts(url)
        }
        return total
    }
}
