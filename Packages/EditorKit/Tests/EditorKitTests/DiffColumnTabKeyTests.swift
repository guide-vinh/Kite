import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// AUDIT3 KB1 (hosted live run): Tab and ⇧Tab in a diff move the keyboard to the next and previous control; the
/// read-only diff no longer keeps it (Tab became an ignored insertTab:).
@MainActor
struct DiffColumnTabKeyTests {
    private static let color = TerminalColor(rgb: 0x808080)

    static var configuration: DiffViewConfiguration {
        DiffViewConfiguration(
            fontName: nil, fontSize: 12.5, tabWidth: 4,
            metrics: DiffMetrics(
                rowHeight: 19, hunkRowHeight: 24, barWidth: 3, numberColumnWidth: 36, numberTrailingInset: 8,
                signColumnWidth: 20, emphasisRadius: 3, trailingInset: 16, numberFontSize: 11.5, hunkFontSize: 11.5
            ),
            syntax: SyntaxPalette(
                background: color, foreground: color, selection: color, currentLine: color, lineNumber: color,
                lineNumberCurrent: color, gutterBackground: color, insertionPoint: color, keyword: color,
                string: color, comment: color, number: color, type: color, function: color, punctuation: color
            ),
            colors: DiffPalette(
                addedBackground: color, removedBackground: color, addedEmphasis: color, removedEmphasis: color,
                addedText: color, removedText: color, gutterAdded: color, gutterRemoved: color,
                hunkBackground: color, hunkText: color, filler: color, separator: color,
                conflict: DiffConflictColors(
                    markerBackground: color, oursBackground: color, theirsBackground: color, markerBar: color,
                    oursBar: color, theirsBar: color
                )
            )
        )
    }

    @Test func tabAndBacktabLeaveTheDiff() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 200), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        let content = NSView(frame: window.contentLayoutRect)
        let before = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 22))
        let diff = DiffColumnView(configuration: Self.configuration)
        diff.frame = NSRect(x: 0, y: 40, width: 300, height: 100)
        let after = NSTextField(frame: NSRect(x: 0, y: 160, width: 100, height: 22))
        [before, diff, after].forEach(content.addSubview)
        window.contentView = content
        before.nextKeyView = diff
        diff.nextKeyView = after
        after.nextKeyView = before
        #expect(window.makeFirstResponder(diff))
        diff.insertTab(nil)
        #expect(Self.owner(of: window.firstResponder) === after, "Tab goes to the next control")
        #expect(window.makeFirstResponder(diff))
        diff.insertBacktab(nil)
        #expect(Self.owner(of: window.firstResponder) === before, "Shift-Tab goes to the previous control")
        window.close()
    }

    /// A text field's editor is the window's field editor; the field it edits is its delegate.
    private static func owner(of responder: NSResponder?) -> NSResponder? {
        (responder as? NSTextView).flatMap { $0.delegate as? NSResponder } ?? responder
    }
}
