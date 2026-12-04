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
    /// The current-line band as last invalidated and drawn (kept in step with layout before each draw pass).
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
    /// The pasteboard of Copy, Cut and Paste (`EditorConfiguration.pasteboardName`); general by default.
    var caretPasteboard = NSPasteboard.general
    /// The editor's folding (`EditorTextView+Folding`); `nil` folds nothing.
    var folding: EditorFolding?
    /// The fill and the "⋯" color of a fold's placeholder; `nil` draws none.
    var foldPlaceholderColors: (fill: NSColor, text: NSColor)?
    /// Set from an accepted `shouldChangeText` to `didChangeText`: while the text changes, the layout manager scrolls
    /// ranges of its own into view, which must not unfold anything.
    private var isChangingText = false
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
        reconcileCurrentLine()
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
        drawFoldPlaceholders(in: dirtyRect)
        drawExtraCarets(in: dirtyRect)
    }

    override func mouseDown(with event: NSEvent) {
        if unfoldPlaceholder(at: convert(event.locationInWindow, from: nil)) {
            return
        }
        handleMouseDown(
            at: characterIndexForInsertion(at: convert(event.locationInWindow, from: nil)),
            modifiers: event.modifierFlags,
            clickCount: event.clickCount
        ) {
            super.mouseDown(with: event) // Tracks the mouse: a ⌥-drag makes AppKit's rectangular selection.
        }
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
            return copySelection(sender)
        }
        copyCarets(carets)
    }

    override func cut(_ sender: Any?) {
        guard let carets = multiCarets else {
            return cutSelection(sender)
        }
        cutCarets(carets)
    }

    override func paste(_ sender: Any?) {
        guard let carets = multiCarets else {
            return pasteSelection(sender)
        }
        pasteAtCarets(carets)
    }

    override func pasteAsPlainText(_ sender: Any?) {
        guard let carets = multiCarets else {
            return pasteSelection(sender, plain: true)
        }
        pasteAtCarets(carets)
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        namedPasteboardValidation(of: item.action) ?? super.validateUserInterfaceItem(item)
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        namedPasteboardValidation(of: menuItem.action) ?? super.validateMenuItem(menuItem)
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
        folding?.reveal(ranges.map(\.rangeValue)) // Folds never hide the caret or a selection.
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
        folding?.unfold(touching: [affectedCharRange])
        isChangingText = true
        return true
    }

    override func shouldChangeText(inRanges affectedRanges: [NSValue], replacementStrings: [String]?) -> Bool {
        guard super.shouldChangeText(inRanges: affectedRanges, replacementStrings: replacementStrings) else {
            return false
        }
        folding?.unfold(touching: affectedRanges.map(\.rangeValue)) // An edit in or next to a fold unfolds it.
        isChangingText = true
        return true
    }

    /// The find bar shows its current match through this (also Go to Line and a revealed selection): a fold that
    /// would hide the range unfolds first.
    override func scrollRangeToVisible(_ range: NSRange) {
        if !isChangingText {
            folding?.reveal([range])
        }
        super.scrollRangeToVisible(range)
    }

    override func showFindIndicator(for charRange: NSRange) {
        folding?.reveal([charRange])
        super.showFindIndicator(for: charRange)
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
        isChangingText = false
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
