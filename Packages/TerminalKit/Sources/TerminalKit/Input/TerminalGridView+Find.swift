import AppKit
import TerminalCore

/// Find in the terminal (brief T12 B3, TE-IN-12, ADR 0031 D7). The menu's text-finder actions (Find… ⌘F, Find Next
/// ⌘G, Find Previous ⇧⌘G, Use Selection for Find ⌘E; App `TextFinderCommand`) reach `performTextFinderAction(_:)`
/// by the sender's tag. The bar (`TerminalFindBar`) sits at the top trailing edge; searches run off the main thread
/// (`TerminalFindController`), debounced after a query, option or output change; every visible match is highlighted
/// and next/previous wrap around and scroll the viewport to the current match. Closing clears the highlights and
/// cancels the search.
extension TerminalGridView {
    override func performTextFinderAction(_ sender: Any?) {
        guard let tag = (sender as? any NSValidatedUserInterfaceItem)?.tag,
              let action = NSTextFinder.Action(rawValue: tag)
        else {
            return
        }
        switch action {
        case .showFindInterface:
            showFindBar()
        case .nextMatch:
            findStep(forward: true)
        case .previousMatch:
            findStep(forward: false)
        case .hideFindInterface:
            hideFindBar()
        case .setSearchString:
            useSelectionForFind()
        default:
            break
        }
    }

    /// Show is always enabled; next/previous need a query; hide needs the bar; "use selection" needs a selection.
    func validateFindAction(tag: Int) -> Bool {
        switch NSTextFinder.Action(rawValue: tag) {
        case .showFindInterface:
            true
        case .nextMatch, .previousMatch:
            !(find?.query.isEmpty ?? true)
        case .hideFindInterface:
            find?.isShown ?? false
        case .setSearchString:
            hasSelection
        default:
            false
        }
    }

    /// Opens the bar (once created, it keeps its query), focuses the field with its text selected and searches.
    func showFindBar() {
        let controller = find ?? makeFindController()
        find = controller
        if !controller.isShown {
            controller.isShown = true
            controller.bar.attach(to: self)
            if !controller.query.isEmpty {
                startFindSearch(debounced: false, reveals: true)
            }
        }
        window?.makeFirstResponder(controller.bar.searchField)
        controller.bar.searchField.selectText(nil)
    }

    /// Closes the bar: the search stops, the highlights go and the terminal view is first responder again.
    func hideFindBar() {
        guard let controller = find, controller.isShown else {
            return
        }
        controller.cancel()
        controller.clearResult()
        controller.isShown = false
        controller.bar.removeFromSuperview()
        invalidate([bounds])
        window?.makeFirstResponder(self)
    }

    /// Next or previous match, wrapping around, scrolled into view. With the bar closed it opens first.
    func findStep(forward: Bool) {
        guard let controller = find, !controller.query.isEmpty else {
            return
        }
        if !controller.isShown {
            showFindBar()
        }
        guard controller.step(forward: forward) else {
            return
        }
        updateFindLabel()
        revealCurrentFindMatch()
        invalidate([bounds])
    }

    /// "Use Selection for Find": the selection's first line becomes the query (and is searched when the bar is open).
    func useSelectionForFind() {
        guard let selection, !selection.isEmpty else {
            return
        }
        let text = TerminalSelectionText.text(of: selection, in: engine.reader())
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        guard !firstLine.isEmpty else {
            return
        }
        let controller = find ?? makeFindController()
        find = controller
        controller.bar.searchField.stringValue = firstLine
        findQueryDidChange(firstLine)
    }

    /// The query changed (typing in the bar): searches again after the debounce.
    func findQueryDidChange(_ query: String) {
        guard let controller = find else {
            return
        }
        controller.setQuery(query)
        guard controller.isShown else {
            return
        }
        startFindSearch(debounced: true, reveals: true)
    }

    /// The case toggle changed: searches again after the debounce.
    func findCaseSensitivityDidChange(_ caseSensitive: Bool) {
        guard let controller = find else {
            return
        }
        controller.setCaseSensitive(caseSensitive)
        if controller.isShown {
            startFindSearch(debounced: true, reveals: true)
        }
    }

    /// New output while the bar is open: searches again after the debounce, keeping the current match near where
    /// it was, without scrolling.
    func findOutputDidChange() {
        guard let controller = find, controller.isShown, !controller.query.isEmpty else {
            return
        }
        startFindSearch(debounced: true, reveals: false)
    }
}
