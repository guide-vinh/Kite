import AppKit

/// Bracket matching, auto-close and Show Whitespace: what the configuration turns on, and the bracket pair at the
/// caret after every selection or text change.
extension EditorController {
    /// Sets the text view's auto-close pairs, whitespace marks and bracket colors from `configuration`.
    func applyEditingAids(_ configuration: EditorConfiguration) {
        textView.autoClosePairs = configuration.autoClosesBrackets ? AutoClosePairs(language: configuration.language)
            : nil
        if !configuration.autoClosesBrackets {
            textView.autoClosedOffsets = []
        }
        let lineNumber = NSColor(configuration.palette.lineNumber)
        let markColor = lineNumber.withAlphaComponent(lineNumber.alphaComponent * EditorLayout.whitespaceMarkOpacity)
        let newMarkColor = configuration.showsWhitespace ? markColor : nil
        if newMarkColor != textView.whitespaceMarkColor {
            textView.whitespaceMarkColor = newMarkColor
        }
        textView.bracketColors = (fill: NSColor(configuration.palette.selection), stroke: lineNumber)
        textView.roleAtInsertion = { [weak self] location in
            self?.highlighter.role(insertingAt: location)
        }
        updateBracketMatch()
    }

    /// Finds the pair of the bracket next to the caret (none with a selection or several carets).
    func updateBracketMatch() {
        let selection = textView.selectedRange()
        guard selection.length == 0, textView.selectedRanges.count == 1 else {
            textView.bracketPair = nil
            return
        }
        let highlighter = highlighter
        let lookup = CodeRangeLookup(lineIndex: buffer.lineIndex) { highlighter.tokens(ofLine: $0) }
        textView.bracketPair = BracketMatcher.pair(
            in: buffer.storage.mutableString,
            caret: selection.location,
            limit: EditorLimits.bracketScanLength,
            isCode: lookup.isCode
        )
    }

    /// While soft wrap is on, keeps the text view as wide as the visible text area (before each draw: the window or
    /// the gutter may have changed size since).
    func keepWrapWidth() {
        guard configuration.wrapsLines else {
            return
        }
        let width = EditorViewFactory.wrapWidth(in: scrollView)
        if width > 0, textView.frame.width != width {
            textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
        }
    }

    /// Scrolls the caret's line into view (after soft wrap was turned on or off).
    func revealCaretLine() {
        guard scrollView.contentView.bounds.height > 0 else {
            return
        }
        let caret = NSRange(location: textView.selectedRange().location, length: 0)
        textView.scrollRangeToVisible(caret)
    }
}
