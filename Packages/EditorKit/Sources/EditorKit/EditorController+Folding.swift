import AppKit

/// Code folding (step 44 item 5): the View menu's commands (`EditorFoldAction`), the gutter's markers and the
/// placeholder's look. Folding never moves the text: a fold that would hide the caret first moves the caret to the
/// fold's start (right before its placeholder).
extension EditorController {
    /// Connects the text view, the gutter and the layout to this editor's folding (once, at init).
    func connectFolding() {
        folding.buffer = buffer
        textView.folding = folding
        folding.onChange = { [weak self] in
            self?.textView.needsDisplay = true
            self?.gutter.needsDisplay = true
        }
        gutter.folds = { [weak self] in
            self?.folding.folds ?? FoldSet()
        }
        gutter.foldRegionLines = { [weak self] in
            guard let self else {
                return []
            }
            return folding.displayedRegionLines(language: configuration.language, tabWidth: configuration.tabWidth)
        }
        gutter.onFoldMarkerClick = { [weak self] line in
            self?.toggleFold(atLine: line)
        }
    }

    /// The shown buffer's fold regions (cached until the text or the settings change).
    var foldRegions: [FoldRegion] {
        folding.regions(language: configuration.language, tabWidth: configuration.tabWidth)
    }

    /// The placeholder's width and colors for `configuration` and its `font`.
    func applyFolding(_ configuration: EditorConfiguration, font: NSFont) {
        let label = (EditorTextView.foldPlaceholderText as NSString).size(withAttributes: [.font: font])
        folding.layoutDelegate.placeholderWidth = (label.width + EditorLayout.foldPlaceholderPadding).rounded(.up)
        folding.layoutDelegate.spaceWidth = (" " as NSString).size(withAttributes: [.font: font]).width
        let lineNumber = NSColor(configuration.palette.lineNumber)
        textView.foldPlaceholderColors = (
            fill: lineNumber.withAlphaComponent(lineNumber.alphaComponent * EditorLayout.foldPlaceholderFillOpacity),
            text: lineNumber
        )
    }

    /// Applies `action` at the primary caret (several carets collapse to it first); `false` when nothing changed.
    func perform(_ action: EditorFoldAction) -> Bool {
        folding.relayoutDroppedFolds()
        switch action {
        case .fold:
            return foldAtCaret()
        case .unfold:
            return unfold(atLine: buffer.lineIndex.line(containing: textView.selectedRange().location))
        case .foldAll:
            let open = foldRegions.map(\.hidden).filter { !folding.folds.contains($0) }
            guard !open.isEmpty else {
                return false
            }
            fold(open)
            return true
        case .unfoldAll:
            guard !folding.folds.isEmpty else {
                return false
            }
            folding.unfoldAll()
            return true
        }
    }

    /// The gutter marker of `line`: unfolds its folds, or folds its region.
    @discardableResult
    func toggleFold(atLine line: Int) -> Bool {
        if unfold(atLine: line) {
            return true
        }
        guard let region = foldRegions.first(where: { $0.line == line }) else {
            return false
        }
        fold([region.hidden])
        return true
    }

    /// Unfolds the folds whose header is `line`; `false` when there is none.
    private func unfold(atLine line: Int) -> Bool {
        let index = buffer.lineIndex
        let onLine = folding.folds.folds.filter { index.line(containing: $0.lowerBound) == line }
        guard !onLine.isEmpty else {
            return false
        }
        folding.unfold(onLine)
        return true
    }

    /// Folds the region whose header is the caret's line, else the innermost open region holding the caret.
    private func foldAtCaret() -> Bool {
        let caret = textView.selectedRange().location
        let line = buffer.lineIndex.line(containing: caret)
        let open = foldRegions.filter { !folding.folds.contains($0.hidden) }
        let target = open.first { $0.line == line }
            ?? open.filter { $0.hidden.lowerBound < caret && caret <= $0.hidden.upperBound }
            .min { $0.hidden.count < $1.hidden.count }
        guard let target else {
            return false
        }
        fold([target.hidden])
        return true
    }

    /// Folds `ranges`; a caret they would hide moves to the start of the outermost one holding it first.
    private func fold(_ ranges: [Range<Int>]) {
        textView.collapseCarets()
        let caret = textView.selectedRange()
        let holding = ranges.filter { $0.lowerBound < caret.location && caret.location < $0.upperBound }
            + ranges.filter { $0.lowerBound < NSMaxRange(caret) && NSMaxRange(caret) < $0.upperBound }
        if let outermost = holding.min(by: { $0.lowerBound < $1.lowerBound }) {
            textView.setSelectedRange(NSRange(location: outermost.lowerBound, length: 0))
        }
        folding.fold(ranges)
        textView.scrollRangeToVisible(textView.selectedRange())
    }
}
