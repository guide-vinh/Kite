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
    /// Called when the window's first responder changed (on the main actor, one turn later), and when this view
    /// moved into or out of a window: the controller reports keyboard focus from it.
    var firstResponderChanged: (() -> Void)?
    /// Key combinations handled here while this view has keyboard focus (before text input and menu equivalents).
    var keyCommands: [EditorKeyCommand] = []
    /// The bracket pair at the caret, boxed behind the text (`EditorTextView+Brackets`); `nil` draws none.
    var bracketPair: BracketPair? {
        didSet { invalidateBracketBoxes(oldValue) }
    }

    /// The fill and the outline of the bracket boxes.
    var bracketColors: (fill: NSColor, stroke: NSColor)?
    /// The color of the space and tab marks; `nil` draws none (Show Whitespace off).
    var whitespaceMarkColor: NSColor? {
        didSet { needsDisplay = true }
    }

    /// The pairs typing auto-closes (`EditorTextView+AutoClose`); `nil` turns auto-close off.
    var autoClosePairs: AutoClosePairs?
    /// The role text typed at an offset would get (strings and comments get no pairs); set by the controller.
    var roleAtInsertion: ((Int) -> SyntaxTokenRole?)?
    /// Offsets of closers auto-close inserted that typing the same closer types over, and Backspace deletes with
    /// their opener; kept in step with edits, dropped once the caret leaves them.
    var autoClosedOffsets: [Int] = []
    /// Two or more carets (`EditorTextView+Carets`); `nil` with one, which is AppKit's selection alone.
    var multiCarets: CaretSet? {
        didSet { needsDisplay = true }
    }

    /// Set while the view itself changes the selection for its carets, so the change does not end multi-caret mode.
    var isApplyingCarets = false
    /// The pasteboard Copy, Cut and Paste use with several carets (a private one under test).
    var caretPasteboard = NSPasteboard.general
    private var firstResponderObservation: NSKeyValueObservation?

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
    }

    /// Not used: the editor is never loaded from a nib or archive.
    required init?(coder _: NSCoder) {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        firstResponderObservation = window?.observe(\.firstResponder, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.firstResponderChanged?()
            }
        }
        firstResponderChanged?()
    }

    override func keyDown(with event: NSEvent) {
        if performKeyCommand(for: event) {
            return
        }
        super.keyDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, performKeyCommand(for: event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// Runs the first key command matching `event`; returns whether one did.
    func performKeyCommand(for event: NSEvent) -> Bool {
        guard let command = keyCommands.first(where: { $0.matches(event) }) else {
            return false
        }
        command.action()
        return true
    }

    override func viewWillDraw() {
        willDraw?()
        super.viewWillDraw()
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        drawCurrentLine(in: rect)
        drawBracketBoxes(in: rect)
        drawExtraSelections(in: rect)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawWhitespaceMarks(in: dirtyRect)
        drawExtraCarets(in: dirtyRect)
    }

    override func mouseDown(with event: NSEvent) {
        guard Self.addsCaret(event) else {
            super.mouseDown(with: event)
            return
        }
        let previous = caretSet
        let offset = characterIndexForInsertion(at: convert(event.locationInWindow, from: nil))
        super.mouseDown(with: event) // Tracks the mouse: a ⌥-drag makes AppKit's rectangular selection.
        finishOptionClick(at: offset, previous: previous)
    }

    override func doCommand(by selector: Selector) {
        if let carets = multiCarets {
            if performCaretCommand(selector, on: carets) {
                return
            }
            if !Self.keepsCarets(selector) {
                collapseCarets()
            }
        }
        super.doCommand(by: selector)
    }

    override func copy(_ sender: Any?) {
        guard let carets = multiCarets else {
            return super.copy(sender)
        }
        copyCarets(carets)
    }

    override func cut(_ sender: Any?) {
        guard let carets = multiCarets else {
            return super.cut(sender)
        }
        cutCarets(carets)
    }

    override func paste(_ sender: Any?) {
        guard let carets = multiCarets else {
            return super.paste(sender)
        }
        pasteAtCarets(carets)
    }

    override func pasteAsPlainText(_ sender: Any?) {
        guard let carets = multiCarets else {
            return super.pasteAsPlainText(sender)
        }
        pasteAtCarets(carets)
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        collapseCarets() // The input method composes at the primary caret only.
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
    }

    override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting stillSelectingFlag: Bool
    ) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        adoptSelectionChange(stillSelecting: stillSelectingFlag)
        invalidateCurrentLine()
        pruneAutoClosedOffsets()
        contentsOrSelectionChanged?()
    }

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        guard super.shouldChangeText(in: affectedCharRange, replacementString: replacementString) else {
            return false
        }
        shiftAutoClosedOffsets(for: affectedCharRange, replacementLength: (replacementString as NSString?)?.length)
        return true
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        let replacesSelection = replacementRange.location == NSNotFound || replacementRange == selectedRange()
        let typed = (string as? String) ?? (string as? NSAttributedString)?.string
        if let carets = multiCarets, replacesSelection, !hasMarkedText(), let typed {
            insertAtCarets(typed, carets: carets) // Refused (nothing typed) when read-only.
            return
        }
        if isEditable, replacesSelection, !hasMarkedText(), let typed, insertAutoClosing(typed) {
            return
        }
        super.insertText(string, replacementRange: replacementRange)
    }

    override func deleteBackward(_ sender: Any?) {
        if isEditable, deleteAutoClosedPair() {
            return
        }
        super.deleteBackward(sender)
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
