import CoreKit
import Foundation

/// The discard card's side effects (git spec §5): `GitDiscardFlow` decides, this runs. `confirmDiscard()`, the card's
/// destructive button, is the only way to a discard or a move to the Trash.
extension GitChangesViewModel {
    /// What the card asks about, once its line counts have loaded.
    var discardRequest: GitDiscardRequest? {
        if case let .confirming(request) = discard.phase {
            return request
        }
        return nil
    }

    /// The card to show, worded in `locale`'s language (the view's `\.locale`).
    func discardCard(locale: Locale) -> GitDiscardCard? {
        discardRequest.map { GitDiscardCard(request: $0, bundle: LocalizedBundle.bundle(for: locale), locale: locale) }
    }

    /// Whether the selection has a row that can be discarded (Git > Discard Changes…).
    var canDiscardSelection: Bool {
        GitDiscardRequest(rows: selectedRows) != nil
    }

    /// ⌫ and Git > Discard Changes…: asks. A selection with nothing to discard does nothing.
    func requestDiscardOfSelection() {
        requestDiscard(selectedRows)
    }

    /// Asks about those of `rows` that can be discarded.
    func requestDiscard(_ rows: [GitChangeRow]) {
        guard services != nil, let request = GitDiscardRequest(rows: rows), makeRoomForCard?() != false else { return }
        apply(.request(request))
    }

    /// The card's destructive button.
    func confirmDiscard() {
        apply(.confirm)
    }

    /// Cancel, esc, ↩, a click outside the card, another popup opening.
    func cancelDiscard() {
        if hunkDiscard != nil {
            hunkDiscard = nil
            restoreFocus?()
            return
        }
        guard discard.phase != .idle else { return }
        countsTask?.cancel()
        let wasShown = discardRequest != nil
        apply(.cancel)
        if wasShown {
            restoreFocus?()
        }
    }

    private func apply(_ event: GitDiscardFlow.Event) {
        switch discard.apply(event) {
        case let .loadCounts(row):
            loadCounts(of: row)
        case let .run(operation):
            restoreFocus?()
            enqueue(operation)
        case nil:
            break
        }
    }

    /// Reads the unstaged diff off the main thread; any failure just means the card has no counts to state.
    private func loadCounts(of row: GitChangeRow) {
        guard let diff = services?.diff, let root = presentation?.repositoryRoot else {
            apply(.countsLoaded(nil))
            return
        }
        let request = GitDiffRequest(path: row.repositoryPath, source: .unstaged)
        countsTask = Task { [weak self] in
            var counts: GitDiscardCounts?
            do throws(GitError) {
                counts = try await GitDiscardCounts(result: diff.diff(request, in: root))
            } catch {
                self?.logger.info("Line counts for the discard card are unavailable")
            }
            guard !Task.isCancelled else { return }
            self?.apply(.countsLoaded(counts))
        }
    }

    /// Waits until the card's counts have loaded (tests).
    func waitUntilCountsLoad() async {
        await countsTask?.value
    }
}
