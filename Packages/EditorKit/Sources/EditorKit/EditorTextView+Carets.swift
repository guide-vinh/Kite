import AppKit

/// Multiple carets (step 44 item 4): the `CaretSet` the view shows, ⌥-click, rectangular selections and the drawing of
/// the extra carets and selections.
///
/// With one caret nothing here runs: `multiCarets` is `nil` and AppKit's own selection is the caret (the single-caret
/// typing path is unchanged). With several, `multiCarets` holds them all and AppKit's selection is the primary one,
/// so AppKit draws the primary caret (blinking) or selection, and the bracket highlight, the current-line band, the
/// find bar and the gutter follow it; the others are drawn here (carets without blinking, in the insertion point color;
/// selections in the selection color). Any selection change not made here (a click without ⌥, the find bar, Go to
/// Line, undo) ends multi-caret mode, except a change to several ranges (⌥-drag, Find's Select All), which becomes
/// the carets.
extension EditorTextView {
    /// The carets: the multi-caret set, or AppKit's selection as one caret.
    var caretSet: CaretSet {
        multiCarets ?? CaretSet(ranges: selectedRanges.map(\.rangeValue))
    }

    /// Shows `carets`: several are kept with AppKit selecting the primary; one goes back to AppKit's selection alone.
    /// Scrolls the primary into view when `scrolls`.
    func setCarets(_ carets: CaretSet, scrolls: Bool = true) {
        let clamped = carets.clamped(toLength: textStorage?.length ?? 0)
        folding?.reveal(clamped.ranges) // Every caret, not only the primary AppKit selects.
        let wasApplying = isApplyingCarets
        isApplyingCarets = true
        defer { isApplyingCarets = wasApplying }
        multiCarets = clamped.isMultiple ? clamped : nil
        if clamped.isMultiple {
            autoClosedOffsets = [] // Auto-close and type-over act only with one caret.
        }
        setSelectedRange(clamped.primary.range)
        if scrolls {
            scrollRangeToVisible(clamped.primary.range)
        }
    }

    /// Back to the primary caret alone (Escape, a command that works on one caret); nothing with one caret.
    func collapseCarets() {
        guard let carets = multiCarets else {
            return
        }
        setCarets(carets.collapsedToPrimary)
    }

    /// After AppKit's selection was set from outside: several ranges become the carets, anything else ends
    /// multi-caret mode.
    func adoptSelectionChange(stillSelecting: Bool) {
        guard !isApplyingCarets else {
            return
        }
        let ranges = selectedRanges.map(\.rangeValue)
        if ranges.count > 1, !stillSelecting {
            setCarets(CaretSet(ranges: ranges), scrolls: false)
        } else if multiCarets != nil {
            multiCarets = nil
        }
    }

    /// Whether a mouse-down adds or removes a caret: a single click with ⌥ alone (⌥-drag still selects a rectangle).
    static func addsCaret(modifiers: NSEvent.ModifierFlags, clickCount: Int) -> Bool {
        modifiers.intersection(EditorKeyCommand.comparedModifiers) == .option && clickCount == 1
    }

    /// A mouse-down at the text offset `offset` with `modifiers` and `clickCount`, without the event: `track` runs
    /// AppKit's own tracking (`super.mouseDown`), which sets the selection (a plain click ends multi-caret mode, a
    /// ⌥-drag gives several ranges, adopted as the carets). A single ⌥-click then adds a caret at `offset` or removes
    /// the extra caret there.
    func handleMouseDown(
        at offset: Int,
        modifiers: NSEvent.ModifierFlags,
        clickCount: Int,
        track: () -> Void
    ) {
        guard Self.addsCaret(modifiers: modifiers, clickCount: clickCount) else {
            track()
            return
        }
        let previous = caretSet
        track()
        finishOptionClick(at: offset, previous: previous)
    }

    /// ⌥-click at the text offset `offset` (after AppKit tracked the mouse): adds a caret there, or removes the extra
    /// caret that is there. A ⌥-drag (AppKit's rectangular selection) is left as AppKit made it.
    func finishOptionClick(at offset: Int, previous: CaretSet) {
        let selection = selectedRange()
        guard multiCarets == nil, selectedRanges.count == 1, selection.length == 0 else {
            return
        }
        setCarets(previous.toggling(caretAt: offset), scrolls: false)
    }

    /// Fills the extra carets' selections (not the primary's: AppKit draws it).
    func drawExtraSelections(in rect: NSRect) {
        guard let carets = multiCarets, let layoutManager, let textContainer,
              let color = selectedTextAttributes[.backgroundColor] as? NSColor
        else {
            return
        }
        color.setFill()
        let origin = textContainerOrigin
        for (index, caret) in carets.carets.enumerated() where index != carets.primaryIndex && !caret.isEmpty {
            let glyphs = layoutManager.glyphRange(forCharacterRange: caret.range, actualCharacterRange: nil)
            layoutManager.enumerateEnclosingRects(
                forGlyphRange: glyphs,
                withinSelectedGlyphRange: glyphs,
                in: textContainer
            ) { box, _ in
                let shown = box.offsetBy(dx: origin.x, dy: origin.y)
                if shown.intersects(rect) {
                    shown.intersection(rect).fill(using: .sourceOver)
                }
            }
        }
    }

    /// Draws the extra empty carets as rounded bars in the insertion point color, like AppKit's own (they do not
    /// blink).
    func drawExtraCarets(in rect: NSRect) {
        guard let carets = multiCarets else {
            return
        }
        insertionPointColor.setFill()
        for (index, caret) in carets.carets.enumerated() where index != carets.primaryIndex && caret.isEmpty {
            if let bar = caretRect(at: caret.head), bar.intersects(rect) {
                let radius = bar.width / 2
                NSBezierPath(
                    roundedRect: bar.insetBy(dx: 0, dy: EditorLayout.extraCaretVerticalInset),
                    xRadius: radius,
                    yRadius: radius
                ).fill()
            }
        }
    }

    /// The bar of a caret at `offset` in view coordinates, or `nil` before layout.
    func caretRect(at offset: Int) -> NSRect? {
        guard let layoutManager, let textContainer, let length = textStorage?.length else {
            return nil
        }
        let origin = textContainerOrigin
        let glyphIndex = layoutManager.glyphIndexForCharacter(at: min(offset, length))
        let line: NSRect
        let x: CGFloat
        if offset < length, glyphIndex < layoutManager.numberOfGlyphs {
            line = layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            x = line.minX + layoutManager.location(forGlyphAt: glyphIndex).x
        } else if !layoutManager.extraLineFragmentRect.isEmpty {
            line = layoutManager.extraLineFragmentRect
            x = line.minX + textContainer.lineFragmentPadding
        } else if layoutManager.numberOfGlyphs > 0 {
            line = layoutManager.lineFragmentUsedRect(forGlyphAt: layoutManager.numberOfGlyphs - 1, effectiveRange: nil)
            x = line.maxX
        } else {
            return nil
        }
        let width = EditorLayout.extraCaretWidth
        return NSRect(x: x + origin.x - width / 2, y: line.minY + origin.y, width: width, height: line.height)
    }

    /// The offset one visual line above or below `offset` at the same x (↑ on the first line goes to the start of
    /// the text, ↓ on the last to its end, as AppKit's own ↑ / ↓).
    func verticalOffset(from offset: Int, down: Bool) -> Int {
        guard let bar = caretRect(at: offset), let layoutManager, let textContainer, let length = textStorage?.length
        else {
            return offset
        }
        let used = layoutManager.usedRect(for: textContainer).offsetBy(
            dx: textContainerOrigin.x,
            dy: textContainerOrigin.y
        )
        let target = down ? bar.maxY + bar.height / 2 : bar.minY - bar.height / 2
        if target < used.minY {
            return 0
        }
        if target > used.maxY {
            return length
        }
        return characterIndexForInsertion(at: NSPoint(x: bar.midX, y: target))
    }
}
