import AppKit

/// The line-number gutter: draws numbers for the visible lines only, right-aligned, the insertion line emphasized,
/// and a fold marker column right of them (`LineNumberGutterView+FoldMarkers`). Its width fits the digit count of the
/// last line number (at least `EditorLayout.gutterMinimumDigits`) plus that column. Folded lines get no number; the
/// numbers stay the real line numbers.
final class LineNumberGutterView: NSRulerView {
    /// Supplies the line index of the shown buffer (owned by the buffer, so never copied here).
    var lineIndex: () -> LineIndex = { LineIndex(text: "") }
    var numberColor: NSColor = .secondaryLabelColor
    var currentNumberColor: NSColor = .labelColor
    var fillColor: NSColor = .textBackgroundColor
    /// The folds of the shown buffer (folded lines are skipped, folded headers always show their marker).
    var folds: () -> FoldSet = { FoldSet() }
    /// The header lines of the fold regions, asked only while the pointer is over the gutter (finding them tokenizes
    /// the document; the result is cached by the controller).
    var foldRegionLines: () -> Set<Int> = { [] }
    /// Called with the 0-based header line whose fold marker was clicked.
    var onFoldMarkerClick: ((Int) -> Void)?
    /// Whether the pointer is over the gutter: the markers of open regions show only then.
    var isHovered = false {
        didSet {
            if isHovered != oldValue {
                needsDisplay = true
            }
        }
    }

    private var hoverArea: NSTrackingArea?
    private(set) var font: NSFont = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    private var currentFont: NSFont = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
    private var digitWidth: CGFloat = 0
    /// The width of the fold marker column at the gutter's trailing edge (points).
    private(set) var foldMarkerColumnWidth: CGFloat = 0

    init(scrollView: NSScrollView, textView: NSTextView) {
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        clientView = textView
        setFontSize(NSFont.systemFontSize)
    }

    /// Not used: the gutter is never loaded from a nib or archive.
    required init(coder: NSCoder) {
        super.init(coder: coder)
    }

    /// Sets the number font size (a fraction of the editor font size) and resizes the gutter.
    func setFontSize(_ size: CGFloat) {
        let scaled = size * EditorLayout.gutterFontScale
        font = .monospacedDigitSystemFont(ofSize: scaled, weight: .regular)
        currentFont = .monospacedDigitSystemFont(ofSize: scaled, weight: .semibold)
        digitWidth = ("0" as NSString).size(withAttributes: [.font: currentFont]).width
        foldMarkerColumnWidth = (scaled * EditorLayout.foldMarkerColumnScale).rounded(.up)
        updateThickness()
    }

    /// The gutter width for a document of `lineCount` lines.
    func thickness(forLineCount lineCount: Int) -> CGFloat {
        let digits = max(EditorLayout.gutterMinimumDigits, Self.digitCount(of: lineCount))
        return (CGFloat(digits) * digitWidth + 2 * EditorLayout.gutterHorizontalPadding + foldMarkerColumnWidth)
            .rounded(.up)
    }

    /// Resizes the gutter when the line count's digit count changed.
    func updateThickness() {
        let wanted = thickness(forLineCount: lineIndex().lineCount)
        if ruleThickness != wanted {
            ruleThickness = wanted
        }
    }

    override var requiredThickness: CGFloat {
        ruleThickness
    }

    /// Fills only the gutter's own bounds: views do not clip to their bounds by default (macOS 14+), and the dirty
    /// rect may cover the text next to the ruler, which a plain `dirtyRect.fill()` painted over.
    override func draw(_ dirtyRect: NSRect) {
        let area = dirtyRect.intersection(bounds)
        fillColor.setFill()
        area.fill()
        drawHashMarksAndLabels(in: area)
    }

    override func drawHashMarksAndLabels(in _: NSRect) {
        guard let textView = clientView as? NSTextView else {
            return
        }
        let index = lineIndex()
        let currentLine = index.line(containing: textView.selectedRange().location)
        var markers: [Int: Bool] = [:]
        let lines = shownLines { characters in
            markers = foldMarkers(in: characters, index: index, folds: folds())
        }
        for (line, fragment) in lines {
            let top = convert(NSPoint(x: 0, y: fragment.minY + textView.textContainerOrigin.y), from: textView)
            drawNumber(line + 1, isCurrent: line == currentLine, top: top.y, height: fragment.height)
            if let isFolded = markers[line] {
                drawFoldMarker(isFolded: isFolded, top: top.y, height: fragment.height)
            }
        }
    }

    /// The lines laid out in the text view's visible rect with their line fragments (text container coordinates),
    /// without folded lines; `visible` gets the visible character range first.
    func shownLines(visible: (NSRange) -> Void = { _ in }) -> [(line: Int, fragment: NSRect)] {
        guard let textView = clientView as? NSTextView, let layoutManager = textView.layoutManager,
              let container = textView.textContainer
        else {
            return []
        }
        let index = lineIndex()
        let folds = folds()
        let glyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect, in: container)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        visible(characters)
        var shown: [(line: Int, fragment: NSRect)] = []
        var line = index.line(containing: characters.location)
        while line < index.lineCount, index.lineStart(line) <= NSMaxRange(characters) {
            if line > 0, let hidden = folds.hiddenRange(containing: index.lineStart(line) - 1) {
                line = max(line + 1, index.line(containing: hidden.upperBound)) // A folded line: no number.
                continue
            }
            let fragment = lineFragment(ofLine: line, index: index, layoutManager: layoutManager)
            if !fragment.isEmpty {
                shown.append((line, fragment))
            }
            line += 1
        }
        return shown
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea {
            removeTrackingArea(hoverArea)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self
        )
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with _: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with _: NSEvent) {
        isHovered = false
        toolTip = nil
    }

    override func mouseMoved(with event: NSEvent) {
        isHovered = true
        updateFoldToolTip(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDown(with event: NSEvent) {
        if !clickFoldMarker(at: convert(event.locationInWindow, from: nil)) {
            super.mouseDown(with: event)
        }
    }

    private func lineFragment(ofLine line: Int, index: LineIndex, layoutManager: NSLayoutManager) -> NSRect {
        let start = index.lineStart(line)
        guard start < index.textLength else {
            return layoutManager.extraLineFragmentRect
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: start)
        return layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
    }

    private func drawNumber(_ number: Int, isCurrent: Bool, top: CGFloat, height: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: isCurrent ? currentFont : font,
            .foregroundColor: isCurrent ? currentNumberColor : numberColor,
        ]
        let label = String(number) as NSString
        let size = label.size(withAttributes: attributes)
        let origin = NSPoint(
            x: bounds.width - foldMarkerColumnWidth - EditorLayout.gutterHorizontalPadding - size.width,
            y: top + (height - size.height) / 2
        )
        label.draw(at: origin, withAttributes: attributes)
    }

    private static func digitCount(of value: Int) -> Int {
        var digits = 1
        var rest = value / EditorLayout.decimalBase
        while rest > 0 {
            digits += 1
            rest /= EditorLayout.decimalBase
        }
        return digits
    }
}
