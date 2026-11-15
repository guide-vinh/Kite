import CoreKit
import Foundation

/// Mark resolved (review B-m7): one rule for the diff header's chip and the Changes row. The files are read at the
/// click; with no conflict region left the operation is queued at once, otherwise `markResolvedQuestion` asks first.
extension GitChangesViewModel {
    /// The chip and the row: the files are read off the main thread, after the count before it.
    func markResolved(_ paths: [GitRepositoryPath]) {
        let previous = markResolvedCheck
        markResolvedCheck = Task { [weak self] in
            await previous?.value // One click after another, in order.
            await self?.requestMarkResolved(paths)
        }
    }

    /// Counts the regions left, then marks or asks. Returns when that is decided (tests await it).
    func requestMarkResolved(_ paths: [GitRepositoryPath]) async {
        let remaining = await conflictRegions(in: paths)
        guard remaining > 0 else {
            enqueue(.markResolved(paths))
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

    private func conflictRegions(in paths: [GitRepositoryPath]) async -> Int {
        guard let countConflicts, let root = presentation?.repositoryRoot else {
            return 0
        }
        var total = 0
        for path in paths {
            if let url = Self.url(of: path, in: root) {
                total += await countConflicts(url)
            }
        }
        return total
    }
}
