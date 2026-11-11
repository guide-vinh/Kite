import AppKit

/// The gutter's fold markers (step 44 item 5): a chevron in the column right of the line numbers, pointing down on
/// the header line of an open region (shown only while the pointer is over the gutter) and right on a folded one
/// (always shown). A click in the column on a header line toggles its fold.
extension LineNumberGutterView {
    /// The markers to draw for the lines laid out in `characters`: `true` for a folded header, `false` for an open
    /// region's header (only while hovered).
    func foldMarkers(in characters: NSRange, index: LineIndex, folds: FoldSet) -> [Int: Bool] {
        var markers: [Int: Bool] = [:]
        if isHovered {
            let visible = index.line(containing: characters.location) ... index.line(containing: NSMaxRange(characters))
            for line in foldRegionLines() where visible.contains(line) {
                markers[line] = false
            }
        }
        for hidden in folds.hidden(intersecting: characters.location ..< NSMaxRange(characters) + 1) {
            markers[index.line(containing: hidden.lowerBound)] = true
        }
        return markers
    }

    func drawFoldMarker(isFolded: Bool, top: CGFloat, height: CGFloat) {
        let size = foldMarkerColumnWidth * EditorLayout.foldChevronScale
        let center = NSPoint(x: bounds.width - foldMarkerColumnWidth / 2, y: top + height / 2)
        let half = size / 2
        let quarter = size / 4
        let down: CGFloat = isFlipped ? 1 : -1
        let path = NSBezierPath()
        if isFolded {
            path.move(to: NSPoint(x: center.x - quarter, y: center.y - half * down))
            path.line(to: NSPoint(x: center.x + quarter, y: center.y))
            path.line(to: NSPoint(x: center.x - quarter, y: center.y + half * down))
        } else {
            path.move(to: NSPoint(x: center.x - half, y: center.y - quarter * down))
            path.line(to: NSPoint(x: center.x, y: center.y + quarter * down))
            path.line(to: NSPoint(x: center.x + half, y: center.y - quarter * down))
        }
        path.lineWidth = EditorLayout.foldChevronLineWidth
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        (isFolded ? currentNumberColor : numberColor).setStroke()
        path.stroke()
    }

    /// A click at `point` (gutter coordinates): in the marker column on a header line (open or folded), toggles its
    /// fold and returns `true`.
    func clickFoldMarker(at point: NSPoint) -> Bool {
        guard let line = foldMarkerLine(at: point) else {
            return false
        }
        onFoldMarkerClick?(line)
        return true
    }

    /// The header line whose marker is at `point` (gutter coordinates), or `nil`.
    func foldMarkerLine(at point: NSPoint) -> Int? {
        guard point.x >= bounds.width - foldMarkerColumnWidth, let line = line(at: point) else {
            return nil
        }
        let index = lineIndex()
        let isFolded = !folds().hidden(intersecting: index.contentRange(ofLine: line).location
            ..< NSMaxRange(index.contentRange(ofLine: line)) + 1).isEmpty
        return isFolded || foldRegionLines().contains(line) ? line : nil
    }

    /// "Fold" or "Unfold" over a marker, no tool tip elsewhere.
    func updateFoldToolTip(at point: NSPoint) {
        guard let line = foldMarkerLine(at: point) else {
            toolTip = nil
            return
        }
        let range = lineIndex().contentRange(ofLine: line)
        let isFolded = !folds().hidden(intersecting: range.location ..< NSMaxRange(range) + 1).isEmpty
        toolTip = isFolded ? EditorStrings.unfold : EditorStrings.fold
    }

    /// The line laid out at `point`'s height (gutter coordinates).
    private func line(at point: NSPoint) -> Int? {
        guard let textView = clientView as? NSTextView, let layoutManager = textView.layoutManager,
              let container = textView.textContainer, layoutManager.numberOfGlyphs > 0
        else {
            return nil
        }
        let inText = textView.convert(point, from: self)
        let location = NSPoint(x: 0, y: inText.y - textView.textContainerOrigin.y)
        let glyph = layoutManager.glyphIndex(for: location, in: container)
        let fragment = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        guard fragment.minY <= location.y, location.y < fragment.maxY else {
            return nil
        }
        return lineIndex().line(containing: layoutManager.characterIndexForGlyph(at: glyph))
    }
}
