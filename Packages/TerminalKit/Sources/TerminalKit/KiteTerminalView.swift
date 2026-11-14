import AppKit
import CoreKit
import SwiftTerm

/// SwiftTerm's `LocalProcessTerminalView` with two `NSTextInputClient` fixes (vendor code untouched; SwiftTerm
/// v1.19.0 `MacTerminalView.swift` `insertText(_:replacementRange:isPaste:)`):
/// - SwiftTerm only handles `string as? NSString`; an `NSAttributedString` (which input methods may pass) was
///   silently dropped. It is inserted as its plain string.
/// - SwiftTerm ignores `replacementRange`, so Press-and-Hold ("a", then pick "â") sent "aâ". A range that ends at
///   the cursor now sends that many Backspaces first, through SwiftTerm's own Backspace encoding for the current
///   keyboard mode (see `TextInputReplacement`).
/// Typed text is never logged.
///
/// Brief TS: SwiftTerm's own scroller (a bare `NSScroller` that never fades and makes SwiftTerm reserve its width)
/// is hidden right after SwiftTerm's setup, so the grid uses the full width; Kite's `TerminalOverlayScroller` sits
/// over the trailing edge instead (`KiteTerminalView+OverlayScroller`).
final class KiteTerminalView: LocalProcessTerminalView {
    let overlayScroller = TerminalOverlayScroller()
    /// Set while SwiftTerm reports an output-driven scroll, which does not reveal the scroller.
    var isOutputScroll = false
    /// The overlay scroller is attached (SwiftTerm's setup ran); before that there is no terminal to read.
    var isOverlayScrollerReady = false

    /// The user's cursor (Settings) and the DECSCUSR style the running program chose instead; `+Cursor`.
    var cursorSetting = TerminalCursorSetting.default
    var programCursorStyle: CursorStyle?
    var cursorStyleScanner = TerminalCursorStyleScanner()
    /// Whether Reduce Motion is on (no blink). A test seam, with `observeReduceMotion(_:)` for its changes.
    var reduceMotion: @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    override init(frame: CGRect) {
        super.init(frame: frame)
        installOverlayScroller()
        observeReduceMotion(NSWorkspace.shared.notificationCenter)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// Called on the main actor after each chunk of the shell's output has been fed to the terminal.
    var onOutput: (() -> Void)?

    /// Shift-Return as a new line and copy on select (`+InputBehavior`), read when they apply so Settings changes reach
    /// open tabs; the session provider sets it.
    var inputBehavior: @MainActor () -> TerminalInputBehavior = { TerminalInputBehavior() }
    /// Where copy on select writes; the general pasteboard, as SwiftTerm's Copy. A test seam.
    var selectionPasteboard: NSPasteboard = .general
    /// The press under way (`mouseDown` to `mouseUp`) and whether SwiftTerm changed the selection during it.
    var selectionPress = TerminalSelectionPress()

    /// SwiftTerm's `keyDown` is not open; every key it does not send itself comes here (Return included), after any
    /// composition has had its turn in `hasMarkedText()`.
    override func interpretKeyEvents(_ eventArray: [NSEvent]) {
        if sendsShiftReturnNewline(for: eventArray) {
            return
        }
        super.interpretKeyEvents(eventArray)
    }

    override func mouseDown(with event: NSEvent) {
        selectionPress = TerminalSelectionPress(isPressed: true, clickCount: event.clickCount)
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        finishSelectionPress()
    }

    override func selectionChanged(source: Terminal) {
        super.selectionChanged(source: source)
        if selectionPress.isPressed {
            selectionPress.changedSelection = true
        }
    }

    /// DECSCUSR 0 and RIS go back to the user's cursor, which SwiftTerm does not know (`+Cursor`).
    override func dataReceived(slice: ArraySlice<UInt8>) {
        let cursorEvent = cursorStyleScanner.scan(slice)
        super.dataReceived(slice: slice)
        if let cursorEvent {
            noteProgramCursorStyle(cursorEvent)
        }
        onOutput?()
    }

    /// Every style SwiftTerm shows goes through here: steady while Reduce Motion is on (`+Cursor`).
    override func cursorStyleChanged(source: Terminal, newStyle: CursorStyle) {
        super.cursorStyleChanged(source: source, newStyle: displayedCursorStyle(newStyle))
    }

    /// SwiftTerm measures the cells once, against the scale it sees when the font is set (see
    /// `KiteTerminalView+BackingScale`); measured again for the window's scale.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        fitCellsToBackingScale()
    }

    /// The window moved to a screen of another scale.
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        fitCellsToBackingScale()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateOverlayScroller()
    }

    override func bufferActivated(source: Terminal) {
        super.bufferActivated(source: source)
        updateOverlayScroller()
    }

    /// Output moved the display (SwiftTerm then reports `scrolled(source:position:)` through its delegate).
    override func scrolled(source terminal: Terminal, yDisp: Int) {
        isOutputScroll = true
        super.scrolled(source: terminal, yDisp: yDisp)
        isOutputScroll = false
        updateOverlayScroller()
    }

    /// Every change of the displayed position: from output (above), or from `scrollTo(row:)` (wheel, keys, the knob,
    /// input returning to the bottom), which reveals the scroller.
    override func scrolled(source: TerminalView, position: Double) {
        super.scrolled(source: source, position: position)
        updateOverlayScroller()
        if !isOutputScroll {
            overlayScroller.noteScrollActivity()
        }
    }

    /// `true` while SwiftTerm hands a reply of the terminal itself (not user input) to the delegate.
    private(set) var isForwardingTerminalReply = false

    /// SwiftTerm's replies to a program (device attributes, mouse reports) come through here; typed input goes through
    /// `send(data:)` straight to the delegate. Tells the two apart for the session's `onUserInput`.
    override func send(source: Terminal, data: ArraySlice<UInt8>) {
        isForwardingTerminalReply = true
        defer { isForwardingTerminalReply = false }
        super.send(source: source, data: data)
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        let text: Any = (string as? NSAttributedString)?.string ?? string
        let deletions = TextInputReplacement.backspaceCount(
            replacement: replacementRange,
            selection: selectedRange(),
            hasMarkedText: hasMarkedText()
        )
        for _ in 0 ..< deletions {
            doCommand(by: #selector(deleteBackward(_:)))
        }
        super.insertText(text, replacementRange: replacementRange)
    }

    /// SwiftTerm answers the caret's frame for every range, so during composition the candidate window stayed at the
    /// start of the marked text. Moved right past the marked text before `range`, as the own terminal's `firstRect`.
    override func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        var rect = super.firstRect(forCharacterRange: range, actualRange: actualRange)
        rect.origin.x += CGFloat(markedColumns(before: range.location)) * cellWidth
        return rect
    }

    /// The display columns of the marked text before the UTF-16 location `location` (SwiftTerm's marked range starts
    /// at 0).
    private func markedColumns(before location: Int) -> Int {
        guard hasMarkedText(), location != NSNotFound else {
            return 0
        }
        let length = min(max(location, 0), markedRange().length)
        let marked = attributedSubstring(forProposedRange: NSRange(location: 0, length: length), actualRange: nil)
        return TerminalTextColumns.columns(of: marked?.string ?? "")
    }

    private var cellWidth: CGFloat {
        getOptimalFrameSize().width / CGFloat(getTerminal().cols)
    }
}
