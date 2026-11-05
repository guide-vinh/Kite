import AppKit
import TerminalCore

/// The find bar's wiring and its results on the view (brief T12 B3): building the controller, starting a search,
/// applying its result (current match, label, highlights) and scrolling the current match into view.
extension TerminalGridView {
    /// A find controller whose bar reports to this view (each closure holds the view weakly).
    func makeFindController() -> TerminalFindController {
        let controller = TerminalFindController()
        let bar = controller.bar
        bar.colors = findBarColors
        bar.finderTarget = self
        bar.onQueryChange = { [weak self] query in
            self?.findQueryDidChange(query)
        }
        bar.onNext = { [weak self] in
            self?.findStep(forward: true)
        }
        bar.onPrevious = { [weak self] in
            self?.findStep(forward: false)
        }
        bar.onCaseSensitiveChange = { [weak self] caseSensitive in
            self?.findCaseSensitivityDidChange(caseSensitive)
        }
        bar.onClose = { [weak self] in
            self?.hideFindBar()
        }
        return controller
    }

    /// Searches for the controller's query; an empty query clears the result at once.
    func startFindSearch(debounced: Bool, reveals: Bool) {
        guard let controller = find else {
            return
        }
        guard !controller.query.isEmpty else {
            controller.cancel()
            controller.clearResult()
            updateFindLabel()
            invalidate([bounds])
            return
        }
        controller.schedule(
            debounced: debounced,
            snapshot: { [weak self] in
                self?.engine.snapshot()
            },
            completion: { [weak self] result in
                self?.applyFindResult(result, reveals: reveals)
            }
        )
    }

    /// Takes a finished search: the current match stays near the previous one (or, for the first result, near the
    /// top of the view); the label and highlights follow; `reveals` scrolls the current match into view.
    func applyFindResult(_ result: TerminalSearchResult, reveals: Bool) {
        guard let controller = find, controller.isShown else {
            return
        }
        let anchor = controller.currentMatch?.start ?? TerminalTextPosition(line: viewport.topLine, column: 0)
        controller.apply(result, anchor: anchor)
        updateFindLabel()
        if reveals {
            revealCurrentFindMatch()
        }
        invalidate([bounds])
    }

    func updateFindLabel() {
        guard let controller = find else {
            return
        }
        controller.bar.showCount(
            current: controller.currentIndex,
            total: controller.result.matches.count,
            isTruncated: controller.result.isTruncated,
            hasQuery: !controller.query.isEmpty
        )
    }

    /// Scrolls the viewport so the current match's first line is visible (centred when it was off screen).
    func revealCurrentFindMatch() {
        guard let line = find?.currentMatch?.start.line else {
            return
        }
        let rows = max(drawnRows.count, 1)
        let top = viewport.topLine
        guard line < top || line >= top + rows else {
            return
        }
        let newTop = line - rows / 2
        scrollViewport(by: top - newTop)
    }
}
