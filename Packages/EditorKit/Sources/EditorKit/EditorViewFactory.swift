import AppKit

/// Builds and configures the editor's AppKit views.
@MainActor
enum EditorViewFactory {
    static func makeScrollView() -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        return scrollView
    }

    /// A TextKit 1 text view (explicit `NSLayoutManager`) with every smart substitution and checker off.
    static func makeTextView(layoutManager: NSLayoutManager, size: NSSize) -> EditorTextView {
        let unlimited = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        let container = NSTextContainer(size: unlimited)
        layoutManager.addTextContainer(container)
        let textView = EditorTextView(frame: NSRect(origin: .zero, size: size), textContainer: container)
        textView.minSize = NSSize(width: 0, height: size.height)
        textView.maxSize = unlimited
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainerInset = EditorLayout.textContainerInset
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.usesFontPanel = false
        textView.drawsBackground = true
        turnOffSubstitutions(textView)
        textView.setAccessibilityLabel(EditorStrings.textView)
        return textView
    }

    static func install(textView: EditorTextView, gutter: LineNumberGutterView, in scrollView: NSScrollView) {
        scrollView.documentView = textView
        gutter.setAccessibilityLabel(EditorStrings.lineNumbers)
        scrollView.verticalRulerView = gutter
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
    }

    /// The configured font, or the system monospaced font when the name is `nil` or unknown.
    static func font(for configuration: EditorConfiguration) -> NSFont {
        let size = CGFloat(configuration.fontSize)
        if let name = configuration.fontName, let font = NSFont(name: name, size: size) {
            return font
        }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// Font, text color and a paragraph style with tab stops every `tabWidth` columns.
    static func baseAttributes(
        for configuration: EditorConfiguration,
        font: NSFont
    ) -> [NSAttributedString.Key: Any] {
        let spaceWidth = (" " as NSString).size(withAttributes: [.font: font]).width
        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = []
        paragraph.defaultTabInterval = spaceWidth * CGFloat(configuration.tabWidth)
        return [
            .font: font,
            .foregroundColor: NSColor(configuration.palette.foreground),
            .paragraphStyle: paragraph,
        ]
    }

    static func applyColors(_ palette: SyntaxPalette, to textView: EditorTextView, gutter: LineNumberGutterView) {
        textView.backgroundColor = NSColor(palette.background)
        textView.insertionPointColor = NSColor(palette.insertionPoint)
        textView.selectedTextAttributes = [.backgroundColor: NSColor(palette.selection)]
        textView.currentLineColor = NSColor(palette.currentLine)
        textView.enclosingScrollView?.backgroundColor = NSColor(palette.background)
        gutter.numberColor = NSColor(palette.lineNumber)
        gutter.currentNumberColor = NSColor(palette.lineNumberCurrent)
        gutter.fillColor = NSColor(palette.gutterBackground)
    }

    /// Soft wrap at the view width, or one unlimited-width line per paragraph with horizontal scrolling.
    static func applyWrapping(_ wraps: Bool, to textView: EditorTextView, in scrollView: NSScrollView) {
        guard let container = textView.textContainer else {
            return
        }
        scrollView.hasHorizontalScroller = !wraps
        textView.isHorizontallyResizable = !wraps
        container.widthTracksTextView = wraps
        if wraps {
            let width = wrapWidth(in: scrollView)
            textView.setFrameSize(NSSize(width: width, height: textView.frame.height))
            container.containerSize = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        } else {
            container.containerSize = NSSize(
                width: CGFloat.greatestFiniteMagnitude,
                height: CGFloat.greatestFiniteMagnitude
            )
        }
    }

    /// The width a soft-wrapped text view gets: the clip view's, less the leading inset the overlaid line-number
    /// gutter takes (`NSClipView+LeadingOrigin`), so no wrapped line runs past the visible edge.
    static func wrapWidth(in scrollView: NSScrollView) -> CGFloat {
        let clipView = scrollView.contentView
        return max(0, clipView.bounds.width - clipView.contentInsets.left)
    }

    private static func turnOffSubstitutions(_ textView: NSTextView) {
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.isAutomaticTextCompletionEnabled = false
        textView.smartInsertDeleteEnabled = false
        if #available(macOS 15.0, *) {
            // No Writing Tools button over selected code (ADR 2026-12-04-no-writing-tools-in-code).
            textView.writingToolsBehavior = .none
        }
    }
}
