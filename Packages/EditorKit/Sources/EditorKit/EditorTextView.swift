import AppKit

/// The editor's TextKit 1 text view: current-line band, indentation keys and a pre-draw highlighting hook.
final class EditorTextView: NSTextView {
    /// Called before each draw pass (lazy syntax highlighting of the visible range).
    var willDraw: (() -> Void)?
    /// Called after the text or the selection changed (gutter refresh).
    var contentsOrSelectionChanged: (() -> Void)?
    /// The band behind the insertion line; `nil` draws none.
    var currentLineColor: NSColor? {
        didSet { needsDisplay = true }
    }

    var tabWidth = 1
    var insertsSpacesForTab = false
    /// The last drawn current-line band, invalidated when the selection moves.
    var currentLineRect: NSRect = .zero

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
    }

    /// Not used: the editor is never loaded from a nib or archive.
    required init?(coder _: NSCoder) {
        nil
    }

    override func viewWillDraw() {
        willDraw?()
        super.viewWillDraw()
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        drawCurrentLine(in: rect)
    }

    override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting stillSelectingFlag: Bool
    ) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        invalidateCurrentLine()
        contentsOrSelectionChanged?()
    }

    override func didChangeText() {
        super.didChangeText()
        contentsOrSelectionChanged?()
    }

    override func insertTab(_: Any?) {
        guard isEditable else {
            return
        }
        if selectionSpansLines {
            indentSelectedLines()
        } else {
            insertTabAtCaret()
        }
    }

    override func insertBacktab(_: Any?) {
        guard isEditable else {
            return
        }
        outdentSelectedLines()
    }

    override func insertNewline(_: Any?) {
        guard isEditable else {
            return
        }
        insertNewlineKeepingIndentation()
    }
}
