import AppKit

/// Show Whitespace: a faint middle dot centred on each space and an arrow at the start of each tab, drawn over the
/// text in the drawn rect. Only drawing: the text, its attributes, the undo stack and the change count stay as they
/// are. At most `EditorLimits.whitespaceMarkScanLength` units are checked per draw pass.
extension EditorTextView {
    static let spaceMark = "\u{00B7}"
    static let tabMark = "\u{2192}"

    /// The marks of the spaces and tabs laid out in `rect`; empty while Show Whitespace is off.
    func whitespaceMarks(in rect: NSRect) -> [WhitespaceMark] {
        guard whitespaceMarkColor != nil, let layoutManager, let textContainer,
              let text = textStorage?.mutableString
        else {
            return []
        }
        let origin = textContainerOrigin
        let glyphs = layoutManager.glyphRange(
            forBoundingRect: rect.offsetBy(dx: -origin.x, dy: -origin.y),
            in: textContainer
        )
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let end = min(NSMaxRange(characters), characters.location + EditorLimits.whitespaceMarkScanLength)
        var marks: [WhitespaceMark] = []
        var index = characters.location
        let folds = folding?.folds ?? FoldSet()
        while index < end {
            if let hidden = folds.hiddenRange(containing: index) {
                index = hidden.upperBound // Folded text has no marks.
                continue
            }
            let unit = text.character(at: index)
            if unit == CodeUnit.space || unit == CodeUnit.tab {
                let glyph = layoutManager.glyphRange(
                    forCharacterRange: NSRange(location: index, length: 1),
                    actualCharacterRange: nil
                )
                let box = layoutManager.boundingRect(forGlyphRange: glyph, in: textContainer)
                    .offsetBy(dx: origin.x, dy: origin.y)
                if !box.isEmpty, box.intersects(rect) {
                    marks.append(WhitespaceMark(isTab: unit == CodeUnit.tab, box: box))
                }
            }
            index += 1
        }
        return marks
    }

    func drawWhitespaceMarks(in rect: NSRect) {
        guard let color = whitespaceMarkColor else {
            return
        }
        let marks = whitespaceMarks(in: rect)
        guard !marks.isEmpty else {
            return
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular),
            .foregroundColor: color,
        ]
        let space = Self.spaceMark as NSString
        let tab = Self.tabMark as NSString
        let spaceSize = space.size(withAttributes: attributes)
        let tabSize = tab.size(withAttributes: attributes)
        for mark in marks {
            let size = mark.isTab ? tabSize : spaceSize
            let x = mark.isTab ? mark.box.minX : mark.box.midX - size.width / 2
            let point = NSPoint(x: x, y: mark.box.midY - size.height / 2)
            (mark.isTab ? tab : space).draw(at: point, withAttributes: attributes)
        }
    }
}
