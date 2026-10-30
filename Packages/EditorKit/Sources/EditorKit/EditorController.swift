import AppKit

/// Owns one editor's AppKit views (scroll view, TextKit 1 text view, gutter) and its highlighter, and shows an
/// `EditorBuffer`. It is `CodeEditorView`'s coordinator; its members are internal (the App uses `CodeEditorView`).
@MainActor
public final class EditorController: NSObject {
    let scrollView: NSScrollView
    let textView: EditorTextView
    let gutter: LineNumberGutterView
    private let layoutManager: NSLayoutManager
    private(set) var buffer: EditorBuffer
    private(set) var configuration: EditorConfiguration
    private(set) var highlighter: SyntaxHighlighter

    init(buffer: EditorBuffer, configuration: EditorConfiguration) {
        self.buffer = buffer
        self.configuration = configuration
        layoutManager = NSLayoutManager()
        layoutManager.allowsNonContiguousLayout = true
        scrollView = EditorViewFactory.makeScrollView()
        textView = EditorViewFactory.makeTextView(layoutManager: layoutManager, size: scrollView.contentSize)
        gutter = LineNumberGutterView(scrollView: scrollView, textView: textView)
        highlighter = SyntaxHighlighter(
            buffer: buffer,
            layoutManager: layoutManager,
            language: configuration.language,
            palette: configuration.palette,
            isEnabled: configuration.highlightsSyntax
        )
        super.init()
        buffer.storage.addLayoutManager(layoutManager)
        EditorViewFactory.install(textView: textView, gutter: gutter, in: scrollView)
        textView.delegate = self
        connectCallbacks()
        buffer.observer = self
        applyConfiguration(configuration)
    }

    /// Shows `buffer` and `configuration` (called on every SwiftUI update; does nothing when unchanged).
    func update(buffer newBuffer: EditorBuffer, configuration newConfiguration: EditorConfiguration) {
        if newBuffer !== buffer {
            attach(newBuffer)
            applyConfiguration(newConfiguration)
        } else if newConfiguration != configuration {
            applyConfiguration(newConfiguration)
        }
    }

    /// Disconnects the views from the buffer's text storage (the buffer may outlive this editor).
    func detach() {
        if buffer.observer === self {
            buffer.observer = nil
        }
        buffer.storage.removeLayoutManager(layoutManager)
    }

    /// Lexes and colors the visible lines; runs before each draw of the text view.
    func updateHighlighting() {
        gutter.updateThickness()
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
        buffer = newBuffer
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
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.scroll(.zero)
    }

    private func connectCallbacks() {
        textView.willDraw = { [weak self] in
            self?.updateHighlighting()
        }
        textView.contentsOrSelectionChanged = { [weak self] in
            self?.gutter.needsDisplay = true
        }
        gutter.lineIndex = { [weak self] in
            self?.buffer.lineIndex ?? LineIndex(text: "")
        }
    }

    private func applyConfiguration(_ newConfiguration: EditorConfiguration) {
        configuration = newConfiguration
        let font = EditorViewFactory.font(for: newConfiguration)
        let attributes = EditorViewFactory.baseAttributes(for: newConfiguration, font: font)
        buffer.applyBaseAttributes(attributes)
        textView.typingAttributes = attributes
        textView.isEditable = newConfiguration.isEditable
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
        textView.needsDisplay = true
        gutter.needsDisplay = true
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
}
