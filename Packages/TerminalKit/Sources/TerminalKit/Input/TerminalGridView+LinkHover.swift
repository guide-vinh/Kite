import AppKit
import TerminalCore

/// ⌘-hover over links (brief T12 B1, ADR 0031 D9): while ⌘ is held and the pointer is over an OSC 8 link or a
/// detected URL, the link's cells are underlined, the cursor is the pointing hand and the tooltip shows the target
/// (cut to `TerminalKitLimits.maxLinkToolTipLength`; never logged). Without ⌘ only a found image or
/// folder path is shown (underline and pointing hand, no tooltip) while its single click setting is on (IMAGECLICK,
/// FOLDERLINK); other links never open on a plain click. Re-checked on `mouseMoved`, `flagsChanged`, scrolling and new output; only the
/// rows of the old and new link are redrawn. An agent tool path or a bare path is underlined only once it is known to
/// open in the editor (step 50 X4b, FR-TERM-55; `TerminalPathLinkVerifier`).
extension TerminalGridView {
    override func flagsChanged(with event: NSEvent) {
        linkHover.isCommandHeld = event.modifierFlags.contains(.command)
        refreshLinkHover()
        super.flagsChanged(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        linkHover.pointer = nil
        refreshLinkHover()
        super.mouseExited(with: event)
    }

    /// Takes the pointer and ⌘ state of a mouse-moved event and re-checks the link under it.
    func trackLinkHover(with event: NSEvent) {
        linkHover.pointer = convert(event.locationInWindow, from: nil)
        linkHover.isCommandHeld = event.modifierFlags.contains(.command)
        refreshLinkHover()
    }

    /// Looks up the link under the pointer again; when it changed, redraws the rows of both, and updates the tooltip
    /// and the cursor.
    func refreshLinkHover() {
        let target = hoveredLinkTarget()
        if target != nil {
            NSCursor.pointingHand.set()
        }
        let tip = linkHover.isCommandHeld ? target.map { Self.linkToolTip(for: $0.uri) } : nil
        if toolTip != tip {
            toolTip = tip
        }
        guard target != linkHover.target else {
            return
        }
        let rows = linkViewRows(linkHover.target).union(linkViewRows(target))
        linkHover.target = target
        if target == nil, linkHover.pointer != nil {
            NSCursor.iBeam.set()
        }
        window?.invalidateCursorRects(for: self)
        invalidate(rowRects(rows))
    }

    /// The link under the pointer while ⌘ is held and no button is pressed; without ⌘ only an image or folder path, when
    /// a plain click opens it. An image path (G11) or a folder path (FOLDERLINK) counts once it was found, underlined
    /// under the reading that named it (`foundPath`); an agent tool path or a bare path (step 50 X4b) once
    /// `pathLinkVerifier` found it opens in the editor.
    func hoveredLinkTarget() -> TerminalLinkTarget? {
        let isCommandHeld = linkHover.isCommandHeld
        let behavior = inputBehavior()
        let images = isCommandHeld || behavior.opensImagePathsOnClick
        let folders = isCommandHeld || behavior.opensFolderPathsOnClick
        guard images || folders, mouse.gesture == nil, let point = linkHover.pointer, bounds.contains(point),
              !drawnRows.isEmpty
        else {
            pathLinkVerifier.reset()
            imagePathVerifier.reset()
            folderPathVerifier.reset()
            return nil
        }
        let position = textPosition(at: point, granularity: .word)
        let link = TerminalLinkHit.link(at: position, in: engine.reader())
        if let found = foundPath(at: position, link: link, images: images, folders: folders) {
            pathLinkVerifier.reset()
            return found
        }
        guard isCommandHeld, let link, link.imagePath == nil else {
            pathLinkVerifier.reset()
            return nil
        }
        guard let location = link.pathLocation, location.form.requiresProjectFile else {
            pathLinkVerifier.reset()
            return link
        }
        let opens = pathLinkVerifier.opensInEditor(location, projectRoot: projectRoot, shellFolder: pathLinkFolder)
        return opens ? link : nil
    }

    /// The rects (view coordinates) of the hovered link's visible cells, where the cursor is the pointing hand.
    var linkCursorRects: [CGRect] {
        visibleCellRects(of: linkHover.target?.cellRanges ?? [])
    }

    /// The view rects of the visible parts of `ranges` (absolute lines, one range per line).
    func visibleCellRects(of ranges: [Range<TerminalTextPosition>]) -> [CGRect] {
        let top = viewport.topLine
        return ranges.compactMap { range in
            let row = range.lowerBound.line - top
            let count = range.upperBound.column - range.lowerBound.column
            guard row >= 0, row < drawnRows.count, count > 0 else {
                return nil
            }
            return renderer.cellRect(row: row, column: range.lowerBound.column, span: count)
        }
    }

    /// The view rows `target`'s cells are drawn on (rows outside the view included; `rowRects` drops them).
    private func linkViewRows(_ target: TerminalLinkTarget?) -> IndexSet {
        var rows = IndexSet()
        for range in target?.cellRanges ?? [] {
            let row = range.lowerBound.line - viewport.topLine
            if row >= 0 {
                rows.insert(row)
            }
        }
        return rows
    }

    /// The tooltip for a link target: the URI as given, cut to `TerminalKitLimits.maxLinkToolTipLength` characters.
    static func linkToolTip(for uri: String) -> String {
        guard uri.count > TerminalKitLimits.maxLinkToolTipLength else {
            return uri
        }
        return String(uri.prefix(TerminalKitLimits.maxLinkToolTipLength)) + TerminalKitLimits.linkToolTipEllipsis
    }
}
