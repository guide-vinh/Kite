import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Copy and Select All on the real view (brief T11 B test 6, TE-IN-10): plain text on the view's (private)
/// pasteboard, soft wraps joined, menu validation.
@MainActor
struct GridCopyTests {
    private static let copyItem = NSMenuItem(title: "", action: #selector(TerminalGridView.copy(_:)), keyEquivalent: "")
    private static let selectAllItem = NSMenuItem(
        title: "", action: #selector(TerminalGridView.selectAll(_:)), keyEquivalent: ""
    )

    @Test func copyJoinsASoftWrappedLine() throws {
        let harness = try GridMouseHarness()
        let columns = harness.gridColumns
        let text = String((0 ..< columns + 20).map { Character(UnicodeScalar(UInt8(ascii: "a") + UInt8($0 % 26))) })
        harness.feed(text)
        try harness.drag(from: (0, 0.5), through: [(10, 1.5)])
        #expect(harness.copiedText() == String(text.prefix(columns + 10)))
        let types = harness.pasteboard.types ?? []
        #expect(types.contains(.string))
        #expect(!types.contains(.rtf) && !types.contains(.html))
    }

    @Test func copyIsDisabledWithoutASelection() throws {
        let harness = try GridMouseHarness()
        harness.feed("hello")
        #expect(!harness.view.validateUserInterfaceItem(Self.copyItem))
        #expect(harness.view.validateUserInterfaceItem(Self.selectAllItem))
        try harness.click(column: 1.5, row: 0.5)
        #expect(!harness.view.validateUserInterfaceItem(Self.copyItem))
        harness.pasteboard.clearContents()
        harness.pasteboard.setString("kept", forType: .string)
        harness.view.copy(nil)
        #expect(harness.pasteboard.string(forType: .string) == "kept")
        try harness.drag(from: (0, 0.5), through: [(2, 0.5)])
        #expect(harness.view.validateUserInterfaceItem(Self.copyItem))
    }

    @Test func selectAllCopiesScrollbackAndScreen() throws {
        let harness = try GridMouseHarness()
        harness.feed("first\r\n")
        harness.feedLines(40)
        harness.feed("last")
        harness.view.selectAll(nil)
        #expect(harness.view.validateUserInterfaceItem(Self.copyItem))
        let text = try #require(harness.copiedText())
        let expectedLines = ["first"] + (0 ..< 40).map { "line\($0)" } + ["last"]
        #expect(text.hasPrefix(expectedLines.joined(separator: "\n")))
        #expect(text.trimmingCharacters(in: .newlines) == expectedLines.joined(separator: "\n"))
    }

    @Test func copyCarriesWideCharactersOnce() throws {
        let harness = try GridMouseHarness()
        harness.feed("ab漢字cd")
        try harness.drag(from: (2.6, 0.5), through: [(5.4, 0.5)])
        #expect(harness.copiedText() == "漢字")
    }
}
