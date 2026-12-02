import AppKit
import CoreKit
import SwiftTerm
import TerminalCore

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
    /// Brief 49 P4 (`+CommandBlocks`): the failed-command marks in the left padding, the session's prompt records
    /// (set by `SwiftTermSession`, only with shell integration on), and an output-driven refresh already queued.
    let failureMarkView = TerminalFailureMarkView(frame: .zero)
    var promptRecords: (() -> [TerminalPromptRecord])?
    /// Whether a command finished with output lines, without building the records (context menu validation, fix
    /// round 2 N9); set with `promptRecords`.
    var hasFinishedCommand: (() -> Bool)?
    var isFailureMarkRefreshQueued = false

    /// Set while the session has no theme: the system's colours for the current appearance (`+SystemColors`).
    var followsSystemColors = false

    /// The user's cursor (Settings) and the DECSCUSR style the running program chose instead; `+Cursor`.
    var cursorSetting = TerminalCursorSetting.default
    var programCursorStyle: CursorStyle?
    var cursorStyleScanner = TerminalCursorStyleScanner()
    /// Takes the kitty keyboard protocol's sequences out of the output, so SwiftTerm keeps legacy key encoding and
    /// Control-C stays 0x03 (step 50 x1a2).
    var kittyKeyboardFilter = TerminalKittyKeyboardFilter()
    /// Takes OSC 9 and 777 out of the output whole, across chunks, and hands them to `onAgentOSC`: SwiftTerm's parser
    /// loses one whose text a read splits before a byte in 0x80–0x9F (step 50 follow-up f1).
    var agentOSCFilter = TerminalAgentOSCFilter()
    /// Receives each OSC 9 or 777 taken out (its number and payload); the session's agent-signal relay.
    var onAgentOSC: ((Int, ArraySlice<UInt8>) -> Void)?
    /// Whether Reduce Motion is on (no blink). A test seam, with `observeReduceMotion(_:)` for its changes.
    var reduceMotion: @MainActor () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Drops and ⌘V of files and images (`+Transfer`); `onInsertText` types a drop or pasted paths as a paste (the
    /// session's `insert(text:)`).
    let transfer = TerminalTransferController()
    var onInsertText: ((String) -> Void)?
    /// ⌘-hover over path links (step 50 X4b): Kite's own underline, since SwiftTerm's highlight is internal.
    let pathHover = KiteTerminalPathHover()

    override init(frame: CGRect) {
        super.init(frame: frame)
        pathHover.install(in: self)
        installTransfer() // Under the overlay scroller, which stays the topmost subview.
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
    /// The agent CLI in the pty's foreground now, read at a Shift-Return (CODEXNL); the session sets it.
    var foregroundAgent: @MainActor () -> AgentToolKind? = { nil }
    /// Where copy on select and Copy Clean write; the general pasteboard, as SwiftTerm's Copy. A test seam.
    var selectionPasteboard: NSPasteboard = .general
    /// The press under way (`mouseDown` to `mouseUp`) and whether SwiftTerm changed the selection during it.
    var selectionPress = TerminalSelectionPress()
    /// The selection kept across output, the press's anchor, an Option-press over mouse reporting
    /// (`+SelectionKeeping`).
    var selectionKeeping = SwiftTermSelectionKeeping()

    /// SwiftTerm's `keyDown` is not open; every key it does not send itself comes here (Return included), after any
    /// composition has had its turn in `hasMarkedText()`.
    override func interpretKeyEvents(_ eventArray: [NSEvent]) {
        if sendsShiftReturnNewline(for: eventArray) {
            return
        }
        super.interpretKeyEvents(eventArray)
    }

    override func selectionChanged(source: Terminal) {
        super.selectionChanged(source: source)
        if selectionPress.isPressed {
            selectionPress.changedSelection = true
        }
    }

    /// While a restored tab's saved output is still being fed (`SwiftTermSession.feedRestoredScrollback`), the
    /// shell's output waits in `heldOutput` (fix round 2, N5).
    var holdsOutput = false
    private var heldOutput: [[UInt8]] = []

    /// DECSCUSR 0 and RIS go back to the user's cursor, which SwiftTerm does not know (`+Cursor`). The kitty keyboard
    /// protocol's sequences never reach SwiftTerm (`kittyKeyboardFilter`); OSC 9 and 777 go to `onAgentOSC` instead
    /// (`agentOSCFilter`), and a chunk that held only those still counts as output (`onOutput` hands the signals on).
    override func dataReceived(slice: ArraySlice<UInt8>) {
        guard !holdsOutput else {
            heldOutput.append(Array(slice))
            return
        }
        let filtered = agentOSCFilter.filter(kittyKeyboardFilter.filter(slice))
        for sequence in filtered.extracted {
            onAgentOSC?(sequence.number, sequence.payload[...])
        }
        let output = filtered.output
        guard !output.isEmpty || !filtered.extracted.isEmpty else {
            return // Only a kitty keyboard sequence, or the start of a sequence held for the next chunk.
        }
        if !output.isEmpty {
            let cursorEvent = cursorStyleScanner.scan(output)
            feedKeepingSelection(output)
            if let cursorEvent {
                noteProgramCursorStyle(cursorEvent)
            }
        }
        refreshPathHover()
        queueSelectionCheck()
        onOutput?()
        queueFailureMarkRefresh()
    }

    /// Feeds the shell's output held during the restore, in order, and stops holding.
    func releaseHeldOutput() {
        holdsOutput = false
        let held = heldOutput
        heldOutput = []
        for chunk in held {
            dataReceived(slice: chunk[...])
        }
    }

    /// Brief 49 P3: a ⌘-click on a `path:line[:col]` (`+PathLinks`) is reported here instead of reaching SwiftTerm.
    var onPathLocationClick: ((TerminalPathLocation) -> Void)?
    /// G11: a ⌘-click (`.view`) or the context menu (`.view`, `.quickLook`) on an image path is reported here.
    var onImagePathClick: ((TerminalImagePath, TerminalImageRequest.Action) -> Void)?
    /// The ⌘-press on a `path:line[:col]` this view took, until its release.
    var pathLinkPress: KiteTerminalPathPress?
    /// A plain press on a found image path that selects as usual (`+ImageClick`), until its release or a drag off it.
    var imageClickPress: KiteTerminalPathPress?

    /// A ⌘-press on a path link is taken first (`+PathLinks`), then a plain press on a found image path while the
    /// program reports the mouse (`+ImageClick`); any other press is tracked for copy on select (`+InputBehavior`) and
    /// goes to SwiftTerm.
    override func mouseDown(with event: NSEvent) {
        if beginPathLinkClick(with: event) || beginImageClick(with: event) {
            return
        }
        selectionPress = TerminalSelectionPress(isPressed: true, clickCount: event.clickCount)
        beginSelectionPress(with: event)
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        if pathLinkPress != nil {
            return // The press is on a path link: no selection, nothing reported.
        }
        dropImageClick(ifOff: event)
        anchorSelectionDrag()
        super.mouseDragged(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        if finishPathLinkClick(with: event) {
            return
        }
        super.mouseUp(with: event)
        endSelectionPress()
        finishSelectionPress()
        finishImageClick(with: event)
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
        pathHover.windowDidChange(window)
    }

    /// The window moved to a screen of another scale.
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        fitCellsToBackingScale()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateOverlayScroller()
        updateFailureMarks()
        transfer.layout()
        refreshPathHover()
    }

    /// ⌘V: files, text or an image (`+Transfer`). Here, not in `+Transfer`: SwiftTerm's method cannot be overridden
    /// from an extension.
    override func paste(_ sender: Any) {
        pasteTransfer(sender)
    }

    override func bufferActivated(source: Terminal) {
        super.bufferActivated(source: source)
        updateOverlayScroller()
        updateFailureMarks()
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
        if isOutputScroll {
            queueFailureMarkRefresh()
        } else {
            updateFailureMarks()
        }
        if !isOutputScroll {
            overlayScroller.noteScrollActivity()
        }
        refreshPathHover()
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

    /// The context menu's output items (brief 49 P4) are enabled when the last command printed something; SwiftTerm
    /// validates the rest. Here, not in `+CommandBlocks`: SwiftTerm's method cannot be overridden from an extension.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case TerminalContextMenuAction.selectLastOutput, TerminalContextMenuAction.copyLastOutput:
            !getTerminal().isCurrentBufferAlternate && hasFinishedCommand?() == true
        case TerminalContextMenuAction.copyClean:
            selectionActive
        case TerminalContextMenuAction.openImage, TerminalContextMenuAction.quickLookImage:
            TerminalImageMenuPayload.request(from: item) != nil
        default:
            super.validateUserInterfaceItem(item)
        }
    }

    private var cellWidth: CGFloat {
        getOptimalFrameSize().width / CGFloat(getTerminal().cols)
    }
}
