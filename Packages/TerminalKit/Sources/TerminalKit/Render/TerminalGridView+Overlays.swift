import AppKit
import TerminalCore

/// The overlays the view hands the renderer (brief T12 B1/B3): the ⌘-hovered link's cells and the find matches near
/// the visible rows, with the find colour resolved for the view's appearance.
extension TerminalGridView {
    /// What `draw(_:)` draws over the cells, or nil when there is no hovered link and no find match.
    var overlayDrawState: TerminalOverlayDrawState? {
        let link = linkHover.target?.cellRanges ?? []
        let highlights = visibleFindHighlights()
        guard !link.isEmpty || !highlights.others.isEmpty || !highlights.current.isEmpty else {
            return nil
        }
        var overlay = TerminalOverlayDrawState(firstLine: viewport.topLine)
        overlay.link = link
        overlay.findMatches = highlights.others
        overlay.currentMatch = highlights.current
        if !highlights.others.isEmpty || !highlights.current.isEmpty {
            overlay.findColor = findHighlightRGB()
        }
        return overlay
    }

    /// The cell ranges of the find matches on the visible lines: the current match apart from the others. Empty
    /// while the find bar is closed.
    func visibleFindHighlights() -> (others: [Range<TerminalTextPosition>], current: [Range<TerminalTextPosition>]) {
        guard let find, find.isShown else {
            return ([], [])
        }
        let lines = viewport.topLine ..< viewport.topLine + max(drawnRows.count, 1)
        var others: [Range<TerminalTextPosition>] = []
        var current: [Range<TerminalTextPosition>] = []
        for (index, match) in find.result.matches.enumerated() {
            guard match.end.line >= lines.lowerBound else {
                continue
            }
            if match.start.line >= lines.upperBound {
                break
            }
            if index == find.currentIndex {
                current = match.cellRanges
            } else {
                others += match.cellRanges
            }
        }
        return (others, current)
    }

    /// `NSColor.findHighlightColor` resolved for the view's appearance (light or dark), in sRGB; the selection colour
    /// if it cannot be converted.
    func findHighlightRGB() -> TerminalRGB {
        var rgb = renderer.colors.selection
        effectiveAppearance.performAsCurrentDrawingAppearance {
            guard let color = NSColor.findHighlightColor.usingColorSpace(.sRGB) else {
                return
            }
            rgb = TerminalRGB(
                red: Self.channel(color.redComponent),
                green: Self.channel(color.greenComponent),
                blue: Self.channel(color.blueComponent)
            )
        }
        return rgb
    }

    private static func channel(_ value: CGFloat) -> UInt8 {
        UInt8((min(max(value, 0), 1) * TerminalRGB.channelMax).rounded())
    }
}
