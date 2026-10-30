import AppKit
import CoreKit
@testable import EditorKit

/// A palette with a distinct, exactly comparable color per role.
enum TestPalette {
    static let palette = SyntaxPalette(
        background: TerminalColor(rgb: 0xFFFFFF),
        foreground: TerminalColor(rgb: 0x111111),
        selection: TerminalColor(rgb: 0x3366FF, alpha: 0.3),
        currentLine: TerminalColor(rgb: 0x000000, alpha: 0.05),
        lineNumber: TerminalColor(rgb: 0x888888),
        lineNumberCurrent: TerminalColor(rgb: 0x222222),
        gutterBackground: TerminalColor(rgb: 0xF4F4F4),
        insertionPoint: TerminalColor(rgb: 0x000000),
        keyword: TerminalColor(rgb: 0xAA0001),
        string: TerminalColor(rgb: 0x00AA02),
        comment: TerminalColor(rgb: 0x777703),
        number: TerminalColor(rgb: 0x0000A4),
        type: TerminalColor(rgb: 0x5500A5),
        function: TerminalColor(rgb: 0x0055A6),
        punctuation: TerminalColor(rgb: 0x333307)
    )

    static func configuration(
        language: SyntaxLanguage = .swift,
        tabWidth: Int = 4,
        insertsSpacesForTab: Bool? = nil,
        isEditable: Bool = true
    ) -> EditorConfiguration {
        EditorConfiguration(
            fontSize: 13,
            tabWidth: tabWidth,
            insertsSpacesForTab: insertsSpacesForTab,
            isEditable: isEditable,
            language: language,
            palette: palette
        )
    }
}

/// An editor hosted in an offscreen window, for view-level tests.
@MainActor
final class EditorHarness {
    static let windowSize = NSSize(width: 800, height: 600)

    let buffer: EditorBuffer
    let controller: EditorController
    let window: NSWindow

    init(text: String, configuration: EditorConfiguration = TestPalette.configuration()) {
        _ = NSApplication.shared
        buffer = EditorBuffer(text: text)
        controller = EditorController(buffer: buffer, configuration: configuration)
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.windowSize),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.scrollView
    }

    var textView: EditorTextView {
        controller.textView
    }

    var layoutManager: NSLayoutManager? {
        controller.textView.layoutManager
    }

    /// What the run loop does before drawing: lex and color the visible lines.
    func highlight() {
        controller.updateHighlighting()
    }

    /// The syntax color drawn at `offset`, or `nil` for plain text.
    func color(at offset: Int) -> NSColor? {
        layoutManager?.temporaryAttribute(.foregroundColor, atCharacterIndex: offset, effectiveRange: nil) as? NSColor
    }

    func expected(_ role: SyntaxTokenRole) -> NSColor {
        NSColor(TestPalette.palette.color(for: role))
    }

    /// Types `text` at the caret like the keyboard does.
    func type(_ text: String) {
        textView.insertText(text, replacementRange: textView.selectedRange())
    }

    /// Ends the current undo group, as the end of an event-loop cycle does after a key press (the undo manager
    /// groups by event; without a turn of the run loop every edit of a test would be one undo step).
    func finishEvent() {
        RunLoop.main.run(mode: .default, before: Date())
    }

    func close() {
        controller.detach()
        window.close()
    }
}
