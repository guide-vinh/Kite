import AppKit

/// Owns one editor's AppKit views (scroll view, TextKit 1 text view, gutter) and its highlighter, and shows an
/// `EditorBuffer`. It is `CodeEditorView`'s coordinator; its members are internal (the App uses `CodeEditorView`).
@MainActor
public final class EditorController: NSObject {
    let scrollView: NSScrollView
    let textView: EditorTextView
    let gutter: LineNumberGutterView
    let folding: EditorFolding
    private let layoutManager: NSLayoutManager
    private(set) var buffer: EditorBuffer
    private(set) var configuration: EditorConfiguration
    private(set) var highlighter: SyntaxHighlighter
    /// A restored scroll origin waiting for the scroll view to get a size (an editor created before layout).
    private var pendingScrollOrigin: CGPoint?
    /// A requested selection to scroll into view once the scroll view has a size (`EditorBuffer.requestSelection`).
    var pendingReveal: NSRange?
    /// Called with `true` when keyboard focus enters this editor (its text view, or its find bar) and `false` when it
    /// leaves; only changes are reported.
    var onFocusChange: (@MainActor (Bool) -> Void)?
    /// The focus last reported through `onFocusChange`.
    var lastReportedFocus: Bool?
    /// Watches the find bar closing, to give the keyboard back to the text (`EditorController+FindBarClose`).
    var findBarObservation: NSKeyValueObservation?
    /// Whether the keyboard was in this editor right before its find bar closed.
    var hadFocusBeforeFindBarClosed = false

    init(buffer: EditorBuffer, configuration: EditorConfiguration) {
        self.buffer = buffer
        self.configuration = configuration
        layoutManager = NSLayoutManager()
        layoutManager.allowsNonContiguousLayout = true
        scrollView = EditorViewFactory.makeScrollView()
        textView = EditorViewFactory.makeTextView(layoutManager: layoutManager, size: scrollView.contentSize)
        gutter = LineNumberGutterView(scrollView: scrollView, textView: textView)
        folding = EditorFolding(layoutManager: layoutManager)
        highlighter = SyntaxHighlighter(
            buffer: buffer,
            layoutManager: layoutManager,
            language: configuration.language,
            palette: configuration.palette,
            isEnabled: configuration.highlightsSyntax
        )
        super.init()
        connectFolding()
        buffer.storage.addLayoutManager(layoutManager)
        EditorViewFactory.install(textView: textView, gutter: gutter, in: scrollView)
        textView.delegate = self
        connectCallbacks()
        observeFindBarClose()
        buffer.observer = self
        applyConfiguration(configuration)
        restoreViewState()
    }

    /// Shows `buffer` and `configuration` (called on every SwiftUI update; does nothing when unchanged). A change on
    /// the same buffer that edits the text's attributes (e.g. a font size change) keeps the top visible line at the top
    /// (`EditorController+TopLine`); other changes (e.g. highlighting, background colors) leave the text and the
    /// scroll position alone.
    func update(buffer newBuffer: EditorBuffer, configuration newConfiguration: EditorConfiguration) {
        if newBuffer !== buffer {
            attach(newBuffer)
            applyConfiguration(newConfiguration)
        } else if newConfiguration != configuration {
            let edits = Self.editsTextAttributes(from: configuration, to: newConfiguration)
            let anchor = pendingScrollOrigin == nil && edits ? scrollAnchor() : nil
            let scale = configuration.fontSize > 0 ? newConfiguration.fontSize / configuration.fontSize : 1
            let rewraps = newConfiguration.wrapsLines != configuration.wrapsLines
            applyConfiguration(newConfiguration, previous: configuration)
            if let anchor {
                restore(anchor, offsetScale: CGFloat(scale))
            }
            if rewraps {
                revealCaretLine()
            }
        }
    }

    /// Disconnects the views from the buffer's text storage (the buffer may outlive this editor). While this editor
    /// is the one showing the buffer, its selection and scroll position are stored in the buffer first. An open find
    /// bar is closed first: with it open, removing the layout manager waits on the main thread for the finder's
    /// background search, which never ends while no worker thread is free (brief 32).
    func detach() {
        if buffer.observer === self {
            buffer.viewState = currentViewState
            buffer.observer = nil
        }
        if scrollView.isFindBarVisible {
            let hide = NSMenuItem()
            hide.tag = NSTextFinder.Action.hideFindInterface.rawValue
            textView.performTextFinderAction(hide)
        }
        buffer.storage.removeLayoutManager(layoutManager)
    }

    /// The selection (every caret's) and scroll origin this editor shows now.
    var currentViewState: EditorViewState {
        EditorViewState(
            selectedRanges: textView.caretSet.ranges,
            scrollOrigin: pendingScrollOrigin ?? scrollView.contentView.leadingOrigin
        )
    }

    /// Lexes and colors the visible lines; runs before each draw of the text view.
    func updateHighlighting() {
        folding.relayoutDroppedFolds()
        applyPendingScroll()
        gutter.updateThickness()
        keepWrapWidth()
        guard let container = textView.textContainer else {
            return
        }
        let origin = textView.textContainerOrigin
        let visible = textView.visibleRect.offsetBy(dx: -origin.x, dy: -origin.y)
        let glyphs = layoutManager.glyphRange(forBoundingRect: visible, in: container)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        let index = buffer.lineIndex
        let first = index.line(containing: characters.location)
        let last = index.line(containing: NSMaxRange(characters))
        highlighter.highlight(visibleLines: first ..< last + 1)
    }

    private func attach(_ newBuffer: EditorBuffer) {
        detach()
        textView.autoClosedOffsets = []
        buffer = newBuffer
        folding.buffer = newBuffer // Before the layout manager joins the storage: its glyphs hide the new folds.
        newBuffer.storage.addLayoutManager(layoutManager)
        newBuffer.observer = self
        highlighter = SyntaxHighlighter(
            buffer: newBuffer,
            layoutManager: layoutManager,
            language: configuration.language,
            palette: configuration.palette,
            isEnabled: configuration.highlightsSyntax
        )
        highlighter.reset()
        restoreViewState()
    }

    /// Shows the buffer's stored view state (selection clamped to the text); a buffer never shown before starts with
    /// the caret at the top.
    private func restoreViewState() {
        defer { applyBufferRequests() }
        pendingReveal = nil
        guard let state = buffer.viewState else {
            pendingScrollOrigin = nil
            textView.setSelectedRange(NSRange(location: 0, length: 0))
            scrollView.contentView.scroll(toLeadingOrigin: .zero)
            return
        }
        let ranges = state.clampedRanges(toLength: buffer.storage.length)
        if ranges.count > 1 {
            textView.setCarets(CaretSet(ranges: ranges), scrolls: false) // AppKit would drop the empty carets.
        } else {
            textView.selectedRanges = ranges.map { NSValue(range: $0) }
        }
        pendingScrollOrigin = state.scrollOrigin
        applyPendingScroll()
    }

    /// Shows the buffer's pending selection request (it wins over a restored scroll position) and gives the text view
    /// focus when that was requested and the editor is in a window.
    func applyBufferRequests() {
        if let range = buffer.pendingSelection {
            buffer.pendingSelection = nil
            let clamped = EditorViewState(selectedRanges: [range], scrollOrigin: .zero)
                .clampedRanges(toLength: buffer.storage.length)
            textView.selectedRanges = clamped.map { NSValue(range: $0) }
            pendingScrollOrigin = nil
            pendingReveal = clamped.first
            applyPendingScroll()
        }
        if buffer.isFocusRequested, let window = textView.window {
            buffer.isFocusRequested = false
            window.makeFirstResponder(textView)
        }
    }

    /// Scrolls to the pending origin once the clip view has a size; lays the text out down to that point first, so
    /// the text view is tall enough for the origin.
    private func applyPendingScroll() {
        let clipView = scrollView.contentView
        guard clipView.bounds.height > 0 else {
            return
        }
        if let range = pendingReveal {
            pendingReveal = nil
            reveal(range)
        }
        guard let origin = pendingScrollOrigin else {
            return
        }
        pendingScrollOrigin = nil
        if let container = textView.textContainer, origin.y > 0 {
            let height = origin.y + clipView.bounds.height
            layoutManager.ensureLayout(
                forBoundingRect: NSRect(x: 0, y: 0, width: container.size.width, height: height),
                in: container
            )
        }
        clipView.scroll(toLeadingOrigin: origin)
    }

    private func connectCallbacks() {
        textView.willDraw = { [weak self] in
            self?.updateHighlighting()
        }
        textView.contentsOrSelectionChanged = { [weak self] in
            self?.gutter.needsDisplay = true
            self?.updateBracketMatch()
        }
        textView.firstResponderChanged = { [weak self] in
            self?.applyBufferRequests() // A focus request made before the editor was in a window.
            self?.reportFocus()
        }
        gutter.lineIndex = { [weak self] in
            self?.buffer.lineIndex ?? LineIndex(text: "")
        }
    }

    /// Applies `newConfiguration`; `previous` is the configuration shown before on the same buffer (`nil` for a new
    /// editor or buffer, which sets everything).
    private func applyConfiguration(_ newConfiguration: EditorConfiguration, previous: EditorConfiguration? = nil) {
        configuration = newConfiguration
        let font = EditorViewFactory.font(for: newConfiguration)
        let attributes = EditorViewFactory.baseAttributes(for: newConfiguration, font: font)
        applyTextAttributes(attributes, for: newConfiguration, previous: previous)
        textView.typingAttributes = attributes
        textView.isEditable = newConfiguration.isEditable
        textView.caretPasteboard = newConfiguration.pasteboardName.map { NSPasteboard(name: .init($0)) } ?? .general
        textView.tabWidth = newConfiguration.tabWidth
        textView.insertsSpacesForTab = newConfiguration.insertsSpacesForTab
            ?? !IndentationDetector.usesTabs(in: buffer.storage.mutableString)
        EditorViewFactory.applyColors(newConfiguration.palette, to: textView, gutter: gutter)
        EditorViewFactory.applyWrapping(newConfiguration.wrapsLines, to: textView, in: scrollView)
        gutter.setFontSize(font.pointSize)
        highlighter.configure(
            language: newConfiguration.language,
            palette: newConfiguration.palette,
            isEnabled: newConfiguration.highlightsSyntax
        )
        applyEditingAids(newConfiguration)
        applyFolding(newConfiguration, font: font)
        textView.needsDisplay = true
        gutter.needsDisplay = true
    }

    /// Sets the text's attributes only as far as they change. Re-setting the font and paragraph style lays the whole
    /// text out again and, on a long text, AppKit then loses the scroll position (the top-line anchor restores it for
    /// layout changes); a change that keeps the layout (colors, highlighting, editability, language) must not cause
    /// that, so it sets at most the text color.
    private func applyTextAttributes(
        _ attributes: [NSAttributedString.Key: Any],
        for newConfiguration: EditorConfiguration,
        previous: EditorConfiguration?
    ) {
        guard let previous, !Self.changesLayout(from: previous, to: newConfiguration) else {
            buffer.applyBaseAttributes(attributes)
            return
        }
        if previous.palette.foreground != newConfiguration.palette.foreground {
            buffer.applyBaseForeground(NSColor(newConfiguration.palette.foreground))
        }
    }
}

extension EditorController: NSTextViewDelegate {
    /// Undo lives in the buffer, so it survives the view being rebuilt.
    public func undoManager(for _: NSTextView) -> UndoManager? {
        buffer.undoManager
    }
}

extension EditorController: EditorBufferObserver {
    func buffer(_: EditorBuffer, didEditLines edit: LineIndexEdit) {
        highlighter.bufferDidEdit(edit)
        gutter.needsDisplay = true
    }

    func bufferDidRequestViewChange(_: EditorBuffer) {
        applyBufferRequests()
    }

    func buffer(_: EditorBuffer, perform action: EditorLineAction) -> Bool {
        perform(action)
    }

    func bufferDidRequestNextOccurrence(_: EditorBuffer) -> Bool {
        selectNextOccurrence()
    }

    func buffer(_: EditorBuffer, performFold action: EditorFoldAction) -> Bool {
        perform(action)
    }
}
