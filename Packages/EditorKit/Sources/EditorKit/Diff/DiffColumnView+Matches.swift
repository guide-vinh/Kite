import AppKit

/// Shows the find bar's matches. `NSTextFinder` marks matches itself only by dimming the content, through an overlay
/// made for text views; with the dimming off the client draws them (ADR 0039). Every match gets the system's find
/// highlight and the current one, the selection, an orange plate; both carry black text, as the system's highlight
/// does, so they read the same on any band.
extension DiffColumnView {
    /// New matches arrived. The current one stays when it is still a match; otherwise the next match from the
    /// selection (from the top of what is visible, without one) becomes current.
    func showMatches(_ ranges: [NSRange]) {
        findMatches = DiffFindMatches(ranges)
        guard !findMatches.contains(selection) else {
            return
        }
        let start = selection.length > 0 ? selection.location : firstVisibleCharacter
        if let match = findMatches.first(atOrAfter: start) {
            selection = match
            scrollRangeToVisible(match)
        }
    }

    private var firstVisibleCharacter: Int {
        visibleCharacterRanges.first?.rangeValue.location ?? 0
    }

    /// Draws the matches in the row at `index` over its text.
    func drawMatches(inRow index: Int, x: CGFloat, rect: NSRect, font: NSFont) {
        let row = column.rows[index]
        let start = column.rowOffsets[index]
        let length = row.text.utf16.count
        let matches = findMatches.overlapping(NSRange(location: start, length: length))
        guard !matches.isEmpty else {
            return
        }
        let line = renderer.line(for: row, at: index)
        let matchLine = renderer.matchLine(for: row)
        for match in matches {
            let lower = max(match.location - start, 0)
            let upper = min(NSMaxRange(match) - start, length)
            let from = x + CTLineGetOffsetForStringIndex(line, lower, nil)
            let to = x + CTLineGetOffsetForStringIndex(line, upper, nil)
            let plate = NSRect(x: from, y: rect.minY, width: to - from, height: rect.height)
                .insetBy(dx: 0, dy: EditorLayout.diffMatchVerticalInset)
            drawMatch(in: plate, isCurrent: match == selection) {
                drawText(matchLine, x: x, rect: rect, font: font)
            }
        }
    }

    private func drawMatch(in plate: NSRect, isCurrent: Bool, text: () -> Void) {
        let radius = CGFloat(configuration.metrics.emphasisRadius)
        let path = NSBezierPath(roundedRect: plate, xRadius: radius, yRadius: radius)
        (isCurrent ? NSColor.systemOrange : NSColor.findHighlightColor).setFill()
        path.fill()
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        text()
        NSGraphicsContext.restoreGraphicsState()
    }
}
