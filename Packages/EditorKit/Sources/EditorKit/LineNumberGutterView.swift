import AppKit

/// The line-number gutter: draws numbers for the visible lines only, right-aligned, the insertion line emphasized.
/// Its width fits the digit count of the last line number (at least `EditorLayout.gutterMinimumDigits`).
final class LineNumberGutterView: NSRulerView {
    /// Supplies the line index of the shown buffer (owned by the buffer, so never copied here).
    var lineIndex: () -> LineIndex = { LineIndex(text: "") }
    var numberColor: NSColor = .secondaryLabelColor
    var currentNumberColor: NSColor = .labelColor
    var fillColor: NSColor = .textBackgroundColor
    private(set) var font: NSFont = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    private var currentFont: NSFont = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
    private var digitWidth: CGFloat = 0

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
        updateThickness()
    }

    /// The gutter width for a document of `lineCount` lines.
    func thickness(forLineCount lineCount: Int) -> CGFloat {
        let digits = max(EditorLayout.gutterMinimumDigits, Self.digitCount(of: lineCount))
        return (CGFloat(digits) * digitWidth + 2 * EditorLayout.gutterHorizontalPadding).rounded(.up)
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
        guard let textView = clientView as? NSTextView, let layoutManager = textView.layoutManager,
              let container = textView.textContainer
        else {
            return
        }
        let index = lineIndex()
        let glyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect, in: container)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let currentLine = index.line(containing: textView.selectedRange().location)
        var line = index.line(containing: characters.location)
        while line < index.lineCount, index.lineStart(line) <= NSMaxRange(characters) {
            let fragment = lineFragment(ofLine: line, index: index, layoutManager: layoutManager)
            if !fragment.isEmpty {
                let top = convert(NSPoint(x: 0, y: fragment.minY + textView.textContainerOrigin.y), from: textView)
                drawNumber(line + 1, isCurrent: line == currentLine, top: top.y, height: fragment.height)
            }
            line += 1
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
            x: bounds.width - EditorLayout.gutterHorizontalPadding - size.width,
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
