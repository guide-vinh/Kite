import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// The top-line scroll anchor (`EditorController+TopLine`) runs only for configuration changes that edit the text's
/// attributes: layout changes (font name, font size, tab width, wrapping) and a new text color. Other changes
/// (highlighting, editability, language, colors other than the text color) leave the text storage alone, so the text
/// is not laid out again — neither by AppKit nor down to the top line by the anchor (on a large file scrolled far
/// down that layout is the expensive part) — and the scroll position does not move.
@MainActor
struct EditorScrollAnchorScopeTests {
    private static let lineCount = 5000
    private static let text = (1 ... lineCount).map { "line \($0)" }.joined(separator: "\n")
    private static let topLine = 3000

    /// A palette that differs from `TestPalette.palette` in every color except, unless given, the text color.
    nonisolated static func otherPalette(foreground: TerminalColor = TestPalette.palette.foreground) -> SyntaxPalette {
        SyntaxPalette(
            background: TerminalColor(rgb: 0x101010),
            foreground: foreground,
            selection: TerminalColor(rgb: 0x5588FF, alpha: 0.4),
            currentLine: TerminalColor(rgb: 0xFFFFFF, alpha: 0.06),
            lineNumber: TerminalColor(rgb: 0x777777),
            lineNumberCurrent: TerminalColor(rgb: 0xDDDDDD),
            gutterBackground: TerminalColor(rgb: 0x181818),
            insertionPoint: TerminalColor(rgb: 0xFFFFFF),
            keyword: TerminalColor(rgb: 0xFF5511),
            string: TerminalColor(rgb: 0x55FF12),
            comment: TerminalColor(rgb: 0x999913),
            number: TerminalColor(rgb: 0x5555F4),
            type: TerminalColor(rgb: 0xAA55F5),
            function: TerminalColor(rgb: 0x55AAF6),
            punctuation: TerminalColor(rgb: 0xCCCC17)
        )
    }

    /// A configuration change that neither alters layout nor the text color.
    enum Change: CaseIterable, CustomTestStringConvertible {
        case palette, highlighting, editability, language

        var testDescription: String {
            "\(self)"
        }

        func apply(to configuration: inout EditorConfiguration) {
            switch self {
            case .palette: configuration.palette = EditorScrollAnchorScopeTests.otherPalette()
            case .highlighting: configuration.highlightsSyntax.toggle()
            case .editability: configuration.isEditable.toggle()
            case .language: configuration.language = configuration.language == .swift ? .plainText : .swift
            }
        }
    }

    @Test func onlyFontTabWidthAndWrappingChangeLayout() {
        let base = TestPalette.configuration()
        #expect(!EditorController.changesLayout(from: base, to: base))
        var font = base
        font.fontName = "Menlo"
        var size = base
        size.fontSize += 1
        var tabs = base
        tabs.tabWidth += 1
        var wrap = base
        wrap.wrapsLines.toggle()
        for changed in [font, size, tabs, wrap] {
            #expect(EditorController.changesLayout(from: base, to: changed))
            #expect(EditorController.editsTextAttributes(from: base, to: changed))
        }
        for change in Change.allCases {
            var changed = base
            change.apply(to: &changed)
            #expect(!EditorController.changesLayout(from: base, to: changed), "\(change)")
            #expect(!EditorController.editsTextAttributes(from: base, to: changed), "\(change)")
        }
        var textColor = base
        textColor.palette = Self.otherPalette(foreground: TerminalColor(rgb: 0xEEEEEE))
        #expect(!EditorController.changesLayout(from: base, to: textColor))
        #expect(EditorController.editsTextAttributes(from: base, to: textColor))
    }

    /// The scroll origin does not move, the text storage is not edited (an attribute edit invalidates the layout:
    /// the first unlaid character would move back), and the anchor path does not run (the layout above the viewport
    /// is invalidated first; the anchor would lay it out again down to the top line, `lineTop(ofLine:)`).
    @Test(arguments: Change.allCases)
    func nonLayoutChangeSkipsTheAnchor(_ change: Change) throws {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()
        harness.controller.scrollToTop(ofLine: Self.topLine)
        let origin = harness.controller.scrollView.contentView.bounds.origin
        let layoutManager = try #require(harness.layoutManager)
        let laidOut = layoutManager.firstUnlaidCharacterIndex()

        var configuration = harness.controller.configuration
        change.apply(to: &configuration)
        harness.controller.update(buffer: harness.buffer, configuration: configuration)

        #expect(harness.controller.scrollView.contentView.bounds.origin == origin)
        #expect(layoutManager.firstUnlaidCharacterIndex() == laidOut, "the text was laid out again")

        // The same change back (the harness starts with `TestPalette.configuration()`), with the layout above the
        // viewport invalidated first.
        let topLineStart = harness.buffer.lineIndex.lineStart(Self.topLine)
        let above = NSRange(location: 0, length: topLineStart)
        layoutManager.invalidateGlyphs(forCharacterRange: above, changeInLength: 0, actualCharacterRange: nil)
        layoutManager.invalidateLayout(forCharacterRange: above, actualCharacterRange: nil)
        let unlaid = layoutManager.firstUnlaidCharacterIndex()
        harness.controller.update(buffer: harness.buffer, configuration: TestPalette.configuration())
        #expect(unlaid < topLineStart)
        #expect(layoutManager.firstUnlaidCharacterIndex() == unlaid, "the anchor laid out down to the top line")
    }

    /// A new text color is a storage attribute edit, after which AppKit lays the text out again: the anchor keeps
    /// the scroll position.
    @Test func textColorChangeKeepsTheScrollPosition() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()
        harness.controller.scrollToTop(ofLine: Self.topLine)
        let origin = harness.controller.scrollView.contentView.bounds.origin

        var configuration = harness.controller.configuration
        configuration.palette = Self.otherPalette(foreground: TerminalColor(rgb: 0xEEEEEE))
        harness.controller.update(buffer: harness.buffer, configuration: configuration)

        #expect(harness.controller.scrollView.contentView.bounds.origin == origin)
        #expect(harness.controller.topVisibleLine() == Self.topLine)
        let color = harness.buffer.storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        #expect(color == NSColor(TerminalColor(rgb: 0xEEEEEE)))
    }
}
