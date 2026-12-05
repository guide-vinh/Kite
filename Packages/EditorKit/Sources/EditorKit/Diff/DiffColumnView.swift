import AppKit

/// One column of a diff: a flipped document view that draws only the rows in its dirty rect, so its cost does not grow
/// with the row count. Sign column first, then the code; hunk headers start at the sign column. Line numbers are the
/// `DiffGutterView` ruler's, so they stay put while the code scrolls sideways. Selection (`+Selection`) and find
/// (`+Finder`) work on `column.text`; keys are in `+Keys`.
final class DiffColumnView: NSView {
    private(set) var column = DiffColumn(rows: [])
    private(set) var configuration: DiffViewConfiguration
    private(set) var geometry: DiffRowGeometry
    let renderer: DiffRowRenderer
    var selection = NSRange(location: 0, length: 0) {
        didSet {
            needsDisplay = true
            selectionDidChange?()
        }
    }

    /// `selection` changed (`DiffSplitFinder`).
    var selectionDidChange: (() -> Void)?
    /// Where a drag selection started.
    var selectionAnchor = 0
    var keyCommands: [EditorKeyCommand] = []
    /// The window's first responder changed: keyboard focus may have entered or left this column or its find bar.
    var firstResponderChanged: (() -> Void)?
    /// Rows drawn since the column was set (tests: the cost follows the visible rows, not the row count).
    private(set) var drawnRowCount = 0
    /// Set by `DiffColumnController`: this view's find bar.
    var textFinder: NSTextFinder?
    /// Where ⌘C puts the selection.
    var pasteboardProvider: @MainActor () -> NSPasteboard = { .general }
    /// What the find bar found (`+Matches`).
    var findMatches = DiffFindMatches() {
        didSet {
            needsDisplay = true
        }
    }

    /// Makes the hunk headers' accessories (`+Accessories`); set on the last column only.
    var accessoryFactory: DiffHunkAccessoryFactory? {
        didSet {
            removeAccessories()
            layoutAccessories()
        }
    }

    /// The accessories on screen, by hunk index.
    var accessories: [Int: any DiffHunkAccessory] = [:]
    /// The trailing edge the fades were last drawn at (`+Fade`).
    var fadeEdge: CGFloat = 0
    private var signFont: NSFont
    /// The window's, not this view's: the find bar's field can lose the keyboard without this view being told.
    private var firstResponderObservation: NSKeyValueObservation?

    init(configuration: DiffViewConfiguration) {
        self.configuration = configuration
        renderer = DiffRowRenderer(configuration: configuration)
        geometry = Self.geometry(for: column, configuration: configuration)
        signFont = Self.signFont(for: configuration)
        super.init(frame: .zero)
        setAccessibilityRole(.textArea)
        setAccessibilityLabel(EditorStrings.diffText)
    }

    /// Not used: the view is never loaded from a nib or archive.
    required init?(coder _: NSCoder) {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        firstResponderObservation = window?.observe(\.firstResponder, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.firstResponderChanged?()
            }
        }
        firstResponderChanged?()
    }

    override var isFlipped: Bool {
        true
    }

    override var isOpaque: Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    /// The x where code starts.
    var codeX: CGFloat {
        CGFloat(configuration.metrics.signColumnWidth)
    }

    /// Shows `column`, keeping the scroll position (the caller clamps it). The selection is dropped: its offsets belong
    /// to the old text.
    func show(_ column: DiffColumn) {
        textFinder?.noteClientStringWillChange()
        self.column = column
        geometry = Self.geometry(for: column, configuration: configuration)
        selection = NSRange(location: 0, length: 0)
        findMatches = DiffFindMatches()
        renderer.invalidate()
        drawnRowCount = 0
        updateSize()
        removeAccessories() // Hunk indexes belong to the old document.
        layoutAccessories()
        needsDisplay = true
    }

    func configure(_ configuration: DiffViewConfiguration) {
        self.configuration = configuration
        renderer.configure(configuration)
        signFont = Self.signFont(for: configuration)
        geometry = Self.geometry(for: column, configuration: configuration)
        updateSize()
        removeAccessories() // Their sizes follow the configuration's text size.
        layoutAccessories()
        needsDisplay = true
    }

    /// Fits the frame to the rows and the clip view.
    func updateSize() {
        let clipView = enclosingScrollView?.contentView
        let clip = clipView?.bounds.size ?? .zero
        let inset = clipView?.contentInsets.left ?? 0 // The ruler: the clip view runs under it.
        let width = codeX + CGFloat(column.widestRowColumns) * renderer.columnWidth
            + CGFloat(configuration.metrics.trailingInset)
        setFrameSize(NSSize(width: max(width, clip.width - inset), height: max(geometry.totalHeight, clip.height)))
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(configuration.syntax.background).setFill()
        dirtyRect.fill()
        let rows = geometry.rows(from: dirtyRect.minY, to: dirtyRect.maxY)
        drawnRowCount += rows.count
        for index in rows {
            draw(row: index, in: dirtyRect)
        }
    }

    private func draw(row index: Int, in dirtyRect: NSRect) {
        let row = column.rows[index]
        let rect = NSRect(
            x: dirtyRect.minX, y: geometry.top(ofRow: index), width: dirtyRect.width,
            height: geometry.height(ofRow: index)
        )
        if let band = DiffRowColors.band(of: row.kind, colors: configuration.colors) {
            NSColor(band).setFill()
            rect.fill(using: .sourceOver)
        }
        drawSelection(inRow: index, rect: rect)
        guard row.kind != .filler else {
            return
        }
        var line = renderer.line(for: row, at: index)
        if row.kind == .hunk {
            line = headerLine(line, fitting: headerLayout(ofRow: index))
        }
        let x = row.kind == .hunk ? 0 : codeX
        drawEmphasis(of: row, line: line, x: x, rect: rect)
        drawSign(of: row, rect: rect)
        let font = row.kind == .hunk ? renderer.hunkFont : renderer.font
        drawText(line, x: x, rect: rect, font: font)
        drawMatches(inRow: index, x: x, rect: rect, font: font)
        drawFade(ofRow: index, line: line, x: x, rect: rect)
    }

    private func drawEmphasis(of row: DiffRow, line: CTLine, x: CGFloat, rect: NSRect) {
        guard !row.emphasis.isEmpty,
              let color = DiffRowColors.emphasis(of: row.kind, colors: configuration.colors)
        else { return }
        NSColor(color).setFill()
        let radius = CGFloat(configuration.metrics.emphasisRadius)
        for span in row.emphasis {
            let start = CTLineGetOffsetForStringIndex(line, span.lowerBound, nil)
            let end = CTLineGetOffsetForStringIndex(line, span.upperBound, nil)
            let plate = NSRect(x: x + start, y: rect.minY, width: end - start, height: rect.height)
            NSBezierPath(roundedRect: plate, xRadius: radius, yRadius: radius).fill()
        }
    }

    private func drawSign(of row: DiffRow, rect: NSRect) {
        guard let sign = DiffRowColors.sign(of: row.kind, colors: configuration.colors) else {
            return
        }
        let text = NSAttributedString(string: sign.text, attributes: [
            .font: signFont, .foregroundColor: NSColor(sign.color),
        ])
        let size = text.size()
        let x = (codeX - size.width) / 2
        text.draw(at: NSPoint(x: x, y: rect.minY + (rect.height - size.height) / 2))
    }

    func drawText(_ line: CTLine, x: CGFloat, rect: NSRect, font: NSFont) {
        guard let context = NSGraphicsContext.current?.cgContext else {
            return
        }
        let baseline = rect.minY + (rect.height + font.ascender + font.descender) / 2
        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private static func geometry(for column: DiffColumn, configuration: DiffViewConfiguration) -> DiffRowGeometry {
        DiffRowGeometry(
            rowCount: column.rows.count,
            hunkRows: column.hunkRows,
            rowHeight: CGFloat(configuration.metrics.rowHeight),
            hunkHeight: CGFloat(configuration.metrics.hunkRowHeight)
        )
    }

    private static func signFont(for configuration: DiffViewConfiguration) -> NSFont {
        .monospacedSystemFont(ofSize: CGFloat(configuration.fontSize), weight: .semibold)
    }
}
