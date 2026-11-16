import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Copy Clean (step 50 A11, FR-TERM-70) on both engines' real views: the context menu item right after Copy, aimed at
/// the clicked view and enabled only with a selection; one action puts the cleaned selection on the view's pasteboard
/// at once while the selection and the keyboard focus stay; plain Copy's text keeps the markers; ⌥⌘C reaches the main
/// menu (the views decline it as a key equivalent) and writes nothing to the program. Private pasteboards only.
@MainActor
struct TerminalCopyCleanTests {
    private static let rule = String(repeating: "\u{2500}", count: 12)
    /// An invented agent screen: the rounded welcome box, an answer with its hanging indent, a tool result.
    static let screen = [
        "\u{256D}" + rule + "\u{256E}",
        "\u{2502} \u{273B} Welcome  \u{2502}",
        "\u{2570}" + rule + "\u{256F}",
        "\u{23FA} The parser splits",
        "  the input.",
        "  \u{23BF}  Updated Meadow.swift",
    ]
    static let cleaned = "\u{273B} Welcome\nThe parser splits\nthe input.\nUpdated Meadow.swift"
    /// ⌥⌘C as a US layout reports it (`ç`, key code 8).
    static let optionCommandC = (characters: "\u{E7}", ignoring: "c", keyCode: UInt16(8))

    private static func rightClick() throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private static func optionCommandCEvent(window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.option, .command],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: optionCommandC.characters, charactersIgnoringModifiers: optionCommandC.ignoring,
            isARepeat: false, keyCode: optionCommandC.keyCode
        ))
    }

    private static func window(holding view: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 300), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false // ARC owns it; `close()` must not release it a second time.
        window.contentView = view
        window.makeFirstResponder(view)
        return window
    }

    private static func privatePasteboard() -> NSPasteboard {
        NSPasteboard(name: NSPasteboard.Name("kite.test.copyClean.\(UUID().uuidString)"))
    }

    private static func expectMenu(of view: NSView) throws -> NSMenuItem {
        let menu = try #require(view.menu(for: rightClick()))
        #expect(Array(menu.items.prefix(3).map(\.action)) == [
            #selector(NSText.copy(_:)), TerminalContextMenuAction.copyClean, #selector(NSText.paste(_:)),
        ])
        #expect(menu.items[1].target === view)
        #expect(menu.items[1].title == TerminalBlockStrings.copyClean)
        return menu.items[1]
    }

    private static var bytes: [UInt8] {
        Array(screen.joined(separator: "\r\n").utf8)
    }

    @Test func kiteViewCopiesTheSelectionClean() throws {
        let pasteboard = Self.privatePasteboard()
        defer { pasteboard.releaseGlobally() }
        let session = try KiteSessionTestSupport.makeSession(
            TerminalTestSupport.isolatedConfiguration(
                directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
            ),
            pasteboard: pasteboard
        )
        let view = session.gridView
        let window = Self.window(holding: view)
        defer { window.close() }
        let item = try Self.expectMenu(of: view)
        #expect(!view.validateUserInterfaceItem(item), "nothing selected")
        #expect(!session.copyCleanSelection())
        session.engine.feed(Self.bytes)
        view.selectAll(nil)
        #expect(view.validateUserInterfaceItem(item))
        let plain = try view.copiedText(of: #require(view.selection))
        #expect(plain.contains("\u{23FA}") && plain.contains("\u{2502}"), "plain Copy keeps the drawing")
        pasteboard.clearContents()
        view.copyClean(nil)
        #expect(pasteboard.string(forType: .string)?.trimmingCharacters(in: .newlines) == Self.cleaned)
        #expect(view.hasSelection, "the selection stays")
        #expect(window.firstResponder === view, "the terminal keeps the focus")
        #expect(try !view.performKeyEquivalent(with: Self.optionCommandCEvent(window: window)))
        #expect(session.engine.takeReplies().isEmpty)
    }

    @Test func swiftTermViewCopiesTheSelectionClean() throws {
        let pasteboard = Self.privatePasteboard()
        defer { pasteboard.releaseGlobally() }
        let harness = try TerminalInputHarness(mode: .legacy)
        let view = harness.session.terminalView
        view.selectionPasteboard = pasteboard
        let item = try Self.expectMenu(of: view)
        #expect(!view.validateUserInterfaceItem(item), "nothing selected")
        #expect(!view.copyCleanSelection())
        harness.feed(Self.screen.joined(separator: "\r\n"))
        view.selectAll()
        #expect(view.validateUserInterfaceItem(item))
        let plain = try #require(view.getSelection())
        #expect(plain.contains("\u{23FA}") && plain.contains("\u{2502}"), "plain Copy keeps the drawing")
        let sentBefore = harness.bytes
        view.copyClean(nil)
        #expect(pasteboard.string(forType: .string)?.trimmingCharacters(in: .newlines) == Self.cleaned)
        #expect(view.selectionActive, "the selection stays")
        #expect(harness.window.firstResponder === view, "the terminal keeps the focus")
        #expect(try !view.performKeyEquivalent(with: Self.optionCommandCEvent(window: harness.window)))
        #expect(harness.bytes == sentBefore, "nothing reaches the program")
    }
}
