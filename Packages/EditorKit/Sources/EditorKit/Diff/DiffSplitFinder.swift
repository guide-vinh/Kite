import AppKit

/// The one system find bar of a split diff: it searches `DiffSplitText`, so matches run in reading order over both
/// columns, and gives each column its own part. The bar sits on the column that had focus when it opened. Everything
/// the finder sees is in `DiffSplitText` offsets.
@MainActor
final class DiffSplitFinder: NSObject {
    private let finder = NSTextFinder()
    private let old: DiffColumnController
    private let new: DiffColumnController
    private var text = DiffSplitText.empty
    private var matches = DiffFindMatches()
    private var matchesObservation: NSKeyValueObservation?

    init(old: DiffColumnController, new: DiffColumnController) {
        self.old = old
        self.new = new
        super.init()
        finder.client = self
        finder.findBarContainer = old.scrollView
        finder.isIncrementalSearchingEnabled = true
        finder.incrementalSearchingShouldDimContentView = false
        for column in [old, new] {
            column.view.textFinder = finder
            column.view.selectionDidChange = { [weak self, weak column] in
                if let column {
                    self?.keepOneSelection(changed: column)
                }
            }
        }
        matchesObservation = finder.observe(\.incrementalMatchRanges) { [weak self] _, _ in
            Task { @MainActor in // The finder searches in the background, and may report from there.
                self?.matchesChanged()
            }
        }
    }

    /// The finder goes on after its client does: its indicator's delayed update asks for the client, and a search
    /// still running reports its first match to the bar's container, and it retains neither. So whoever drops this
    /// object first detaches the finder (the view went away, or the style changed).
    func detachFinder() {
        finder.client = nil
        finder.findBarContainer = nil
        matchesObservation = nil
    }

    /// The column whose bar find actions go through: the open bar's, else `target`, which gets the bar.
    func barColumn(for target: DiffColumnController) -> DiffColumnController {
        if let open = [old, new].first(where: \.scrollView.isFindBarVisible) {
            return open
        }
        finder.findBarContainer = target.scrollView
        return target
    }

    /// New rows: the finder drops its matches and searches again only when asked, which gives its bar the keyboard, so
    /// only while the bar has it (`DiffColumnController.show`).
    func show(_ newText: DiffSplitText) {
        finder.noteClientStringWillChange()
        text = newText
        matches = DiffFindMatches()
        let lines = [old.view, new.view]
        guard isBarVisible, let window = old.view.window,
              !lines.contains(where: { window.firstResponder === $0 })
        else {
            return
        }
        finder.performAction(.showFindInterface)
    }

    private var isBarVisible: Bool {
        old.scrollView.isFindBarVisible || new.scrollView.isFindBarVisible
    }

    private func controller(_ side: DiffSplitPlace.Side) -> DiffColumnController {
        side == .old ? old : new
    }

    private func matchesChanged() {
        show(matching: isBarVisible ? finder.incrementalMatchRanges.map(\.rangeValue) : [])
    }

    /// New matches arrived: as `DiffColumnView.showMatches`, for both columns.
    private func show(matching ranges: [NSRange]) {
        let placed = ranges.compactMap { range in text.place(of: range).map { (range, $0) } }
        matches = DiffFindMatches(placed.map(\.0))
        for side in [DiffSplitPlace.Side.old, .new] {
            controller(side).view.findMatches = DiffFindMatches(placed.filter { $0.1.side == side }.map(\.1.range))
        }
        guard !matches.contains(selection) else {
            return
        }
        let start = selection.length > 0 ? selection.location : firstVisibleCharacter
        if let match = matches.first(atOrAfter: start) {
            select(match)
            reveal(match)
        }
    }

    /// The current match or selection: the column with the keyboard first, for a drag made in each.
    private var selection: NSRange {
        let sides: [DiffSplitPlace.Side] = new.hasKeyboardFocus ? [.new, .old] : [.old, .new]
        for side in sides where controller(side).view.selection.length > 0 {
            return text.range(of: controller(side).view.selection, on: side)
        }
        return NSRange(location: 0, length: 0)
    }

    private func select(_ range: NSRange) {
        guard let place = text.place(of: range) else {
            return
        }
        controller(place.side).view.selection = place.range
        controller(place.side == .old ? .new : .old).view.selection = NSRange(location: 0, length: 0)
    }

    /// With the bar open one column holds the current match: a selection made in the other takes over from it.
    private func keepOneSelection(changed: DiffColumnController) {
        guard isBarVisible, changed.view.selection.length > 0 else {
            return
        }
        (changed === old ? new : old).view.selection = NSRange(location: 0, length: 0)
    }

    private var firstVisibleCharacter: Int {
        visibleCharacterRanges.first?.rangeValue.location ?? 0
    }

    private func reveal(_ range: NSRange) {
        guard let place = text.place(of: range) else {
            return
        }
        let column = controller(place.side)
        guard let rect = column.view.rects(forCharacterRange: place.range)?.first?.rectValue else {
            return
        }
        let clip = column.scrollView.contentView
        let inset = max(old.topInset, new.topInset) // One vertical scroll: the bar covers the rows of both columns.
        let viewport = DiffFindReveal.Viewport(
            origin: column.scrollOrigin, width: clip.bounds.width - clip.contentInsets.left,
            height: clip.bounds.height, topInset: inset
        )
        let origin = DiffFindReveal.origin(
            revealing: rect, lineEnd: column.view.lineEnd(ofRow: place.row), in: viewport,
            fadeWidth: EditorLayout.diffCutRowFadeWidth
        )
        column.scroll(to: origin, levelWith: inset)
    }
}

extension DiffSplitFinder: @preconcurrency NSTextFinderClient {
    @objc var string: String {
        text.string
    }

    @objc var isSelectable: Bool {
        true
    }

    @objc var isEditable: Bool {
        false
    }

    @objc var allowsMultipleSelection: Bool {
        false
    }

    @objc var firstSelectedRange: NSRange {
        selection
    }

    @objc var selectedRanges: [NSValue] {
        get { [NSValue(range: selection)] }
        set { select(newValue.first?.rangeValue ?? NSRange(location: 0, length: 0)) }
    }

    @objc var visibleCharacterRanges: [NSValue] {
        let view = old.view
        let rows = view.geometry.rows(from: view.visibleRect.minY, to: view.visibleRect.maxY)
        guard let first = rows.first, let last = rows.last else {
            return []
        }
        return [NSValue(range: text.range(fromRow: first, throughRow: last))]
    }

    /// While the bar has the keyboard the finder reports its current match only this way, never as a selection.
    @objc func scrollRangeToVisible(_ range: NSRange) {
        if matches.contains(range) {
            select(range)
        }
        reveal(range)
    }

    @objc func contentView(at index: Int, effectiveCharacterRange outRange: NSRangePointer) -> NSView {
        let cell = text.cellRange(containing: index)
        outRange.pointee = cell
        return text.place(of: cell).map { controller($0.side).view } ?? old.view
    }

    @objc func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        guard let place = text.place(of: range) else {
            return nil
        }
        return controller(place.side).view.rects(forCharacterRange: place.range)
    }
}
