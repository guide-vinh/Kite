import AppKit

/// Owns a diff's columns (`DiffLinesView`'s coordinator): shows the handle's document in the current style, keeps a
/// split view's columns on one vertical scroll, restores the scroll position and carries out the handle's requests.
@MainActor
public final class DiffLinesController: NSObject {
    let container = DiffContainerView()
    private(set) var handle: DiffViewHandle
    private(set) var style: DiffViewStyle
    private var configuration: DiffViewConfiguration
    private(set) var columns: [DiffColumnController] = []
    /// The split view's find, over both columns; `nil` in unified, where a column finds in itself.
    private var splitFinder: DiffSplitFinder?
    /// The scroll origin to apply once the columns have a size.
    private var pendingOrigin: CGPoint?
    /// The hunk row ⌥↓ / ⌥↑ went to last: a hunk near the end cannot reach the top, so the top row alone would repeat
    /// it.
    private var lastHunkRow: Int?
    private var isSyncing = false
    var onFocusChange: (@MainActor (Bool) -> Void)?
    var keyCommands: [EditorKeyCommand] = [] {
        didSet {
            columns.forEach { $0.view.keyCommands = keyCommands }
        }
    }

    private var lastReportedFocus: Bool?
    /// Each shown diff flashes its scrollers once; a live refresh of the same diff does not flash again.
    private var didFlashScrollers = false
    /// Shows a column's overlay scrollers for a moment; tests record it.
    var flashScrollers: @MainActor (NSScrollView) -> Void = { $0.flashScrollers() }

    init(handle: DiffViewHandle, style: DiffViewStyle, configuration: DiffViewConfiguration) {
        self.handle = handle
        self.style = style
        self.configuration = configuration
        super.init()
        pendingOrigin = handle.scrollOrigin
        container.didLayout = { [weak self] in
            self?.containerDidLayout()
        }
        container.separatorColor = NSColor(configuration.colors.separator)
        handle.observer = self
        rebuildColumns()
    }

    /// Applies new values (every SwiftUI update; nothing happens when unchanged).
    func update(
        handle newHandle: DiffViewHandle,
        style newStyle: DiffViewStyle,
        configuration new: DiffViewConfiguration
    ) {
        if newHandle !== handle {
            detach()
            handle = newHandle
            newHandle.observer = self
            columns.last?.view.accessoryFactory = newHandle.hunkAccessories
            pendingOrigin = newHandle.scrollOrigin
            didFlashScrollers = false
            showDocument()
        }
        if new != configuration {
            configuration = new
            container.separatorColor = NSColor(new.colors.separator)
            columns.forEach { $0.apply(new) }
        }
        if newStyle != style {
            pendingOrigin = CGPoint(x: 0, y: columns.first?.scrollOrigin.y ?? 0)
            style = newStyle
            rebuildColumns()
        }
    }

    /// The view goes away: the scroll position stays in the handle.
    func detach() {
        handle.scrollOrigin = pendingOrigin ?? columns.first?.scrollOrigin ?? .zero
        if handle.observer === self {
            handle.observer = nil
        }
    }

    /// The first row on screen.
    var topRow: Int {
        columns.first?.topRow ?? 0
    }

    /// The view is going for good: `detach`, and the finders let go of their client and container.
    func dismantle() {
        detach()
        splitFinder?.detachFinder()
        columns.forEach { $0.detachFinder() }
    }

    private func rebuildColumns() {
        NotificationCenter.default.removeObserver(self)
        splitFinder?.detachFinder()
        columns.forEach { $0.detachFinder() }
        didFlashScrollers = false
        columns = switch style {
        case .unified: [DiffColumnController(numbers: .both, configuration: configuration)]
        case .split: [
                DiffColumnController(numbers: .old, configuration: configuration, ownsFinder: false),
                DiffColumnController(numbers: .new, configuration: configuration, ownsFinder: false),
            ]
        }
        splitFinder = if style == .split, let old = columns.first, let new = columns.last {
            DiffSplitFinder(old: old, new: new)
        } else {
            nil
        }
        for column in columns {
            column.scrollView.hasVerticalScroller = column === columns.last // One vertical scroll (spec §7).
            column.view.keyCommands = keyCommands
            column.view.pasteboardProvider = { [weak self] in
                self?.handle.pasteboard ?? .general
            }
            column.view.firstResponderChanged = { [weak self] in
                self?.reportFocus()
            }
            NotificationCenter.default.addObserver(
                self, selector: #selector(clipBoundsChanged(_:)),
                name: NSView.boundsDidChangeNotification, object: column.scrollView.contentView
            )
        }
        container.columns = columns.map(\.scrollView)
        columns.last?.view.accessoryFactory = handle.hunkAccessories
        showDocument()
    }

    private func showDocument() {
        let shown: [DiffColumn] = switch style {
        case .unified: [handle.document?.unified ?? DiffColumn(rows: [])]
        case .split: [
                handle.document?.splitOld ?? DiffColumn(rows: []),
                handle.document?.splitNew ?? DiffColumn(rows: []),
            ]
        }
        for (controller, column) in zip(columns, shown) {
            controller.show(column)
        }
        splitFinder?.show(handle.document?.splitText ?? .empty)
        lastHunkRow = nil
        flashScrollersForCutLines()
    }

    /// Lines cut at the pane's edge are only reachable by scrolling, and overlay scrollers stay hidden until the user
    /// scrolls: so the columns that cut a line show their own scroller once. On the next turn, after the scroll views
    /// have tiled for the frame just set.
    private func flashScrollersForCutLines() {
        guard !didFlashScrollers, container.window?.isVisible == true else {
            return
        }
        Task { @MainActor [weak self] in
            self?.flashCutColumns()
        }
    }

    private func flashCutColumns() {
        guard !didFlashScrollers else {
            return
        }
        let cut = columns.filter(\.isCuttingLines)
        guard !cut.isEmpty else {
            return
        }
        didFlashScrollers = true
        cut.forEach { flashScrollers($0.scrollView) }
    }

    private func containerDidLayout() {
        for column in columns {
            column.view.updateSize()
            column.view.trailingEdgeMayHaveMoved()
            column.view.layoutAccessories()
        }
        flashScrollersForCutLines()
        guard let first = columns.first, first.scrollView.contentView.bounds.height > 0 else {
            return
        }
        if let origin = pendingOrigin {
            pendingOrigin = nil
            columns.forEach { $0.scroll(to: origin) }
        }
        applyRequests()
    }

    /// Keeps the columns level and the rulers in step.
    @objc private func clipBoundsChanged(_ notification: Notification) {
        guard let clip = notification.object as? NSClipView else {
            return
        }
        columns.forEach { $0.gutter.needsDisplay = true }
        let scrolled = columns.first { $0.scrollView.contentView === clip }?.view
        scrolled?.trailingEdgeMayHaveMoved()
        scrolled?.layoutAccessories()
        guard !isSyncing else {
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        for column in columns where column.scrollView.contentView !== clip {
            column.scroll(to: CGPoint(x: column.scrollOrigin.x, y: clip.bounds.minY), levelWith: clip.contentInsets.top)
        }
    }

    private func applyRequests() {
        guard let window = container.window, let target = focusTarget else {
            return
        }
        if handle.isFocusRequested {
            handle.isFocusRequested = false
            if !target.hasKeyboardFocus {
                window.makeFirstResponder(target.view)
            }
        }
        if let action = handle.pendingFindAction {
            handle.pendingFindAction = nil
            let column = splitFinder?.barColumn(for: target) ?? target
            let wasAtTop = column.topRow == 0
            column.view.performTextFinderAction(Self.sender(for: action))
            if wasAtTop {
                column.scrollTop(to: 0) // The bar just took room: the first row must not stay under it.
            }
        }
    }

    /// What the find bar found: in a split view, in both columns.
    var findMatchCount: Int {
        columns.reduce(0) { $0 + $1.view.findMatches.count }
    }

    /// The column with keyboard focus, else the first.
    private var focusTarget: DiffColumnController? {
        columns.first(where: \.hasKeyboardFocus) ?? columns.first
    }

    private static func sender(for action: NSTextFinder.Action) -> NSMenuItem {
        let sender = NSMenuItem()
        sender.tag = action.rawValue
        return sender
    }

    private func reportFocus() {
        let isFocused = columns.contains(where: \.hasKeyboardFocus)
        guard isFocused != lastReportedFocus else {
            return
        }
        lastReportedFocus = isFocused
        onFocusChange?(isFocused)
    }
}

extension DiffLinesController: DiffViewHandleObserver {
    func handleFindMatchCount() -> Int {
        findMatchCount
    }

    func handleDidChangeDocument() {
        showDocument()
    }

    func handleDidRequest() {
        applyRequests()
    }

    func handleDidChangeAccessories() {
        columns.last?.view.accessoryFactory = handle.hunkAccessories
    }

    func handleCurrentHunk() -> Int? {
        guard let first = columns.first else {
            return nil
        }
        return DiffHunkNavigator.hunk(containing: currentRow(in: first), hunkRows: first.view.column.hunkRows)
    }

    /// The row the keyboard acts from: the hunk row ⌥↓ / ⌥↑ went to last while it is on screen, else the top row.
    private func currentRow(in first: DiffColumnController) -> Int {
        let visible = first.view.geometry.rows(
            from: first.scrollOrigin.y, to: first.scrollOrigin.y + first.scrollView.contentView.bounds.height
        )
        return lastHunkRow.flatMap { visible.contains($0) ? $0 : nil } ?? first.topRow
    }

    func handle(goToHunk direction: DiffHunkNavigator.Direction) {
        guard let first = columns.first else {
            return
        }
        let current = currentRow(in: first)
        guard let row = DiffHunkNavigator.target(
            hunkRows: first.view.column.hunkRows, from: current, direction: direction
        ) else { return }
        lastHunkRow = row
        let y = first.view.geometry.top(ofRow: row)
        columns.forEach { $0.scrollTop(to: y) }
    }
}
