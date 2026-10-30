import AppKit
@testable import Kite
import SwiftUI
import Testing

/// ⌘⌫ while File > Move to Trash is disabled: the main menu does not consume the key, so AppKit passes the event on
/// to the first responder, and the editor's text view deletes to the start of the line.
@MainActor
struct TrashShortcutRoutingTests {
    /// `kVK_Delete` (the ⌫ key) of `HIToolbox/Events.h`.
    private static let deleteKeyCode: UInt16 = 51
    /// The menu item's key equivalent: `KeyEquivalent.delete` (U+0008); AppKit matches it to the ⌫ key.
    private static let deleteCharacter = String(KeyEquivalent.delete.character)
    /// What the ⌫ key really types: `NSDeleteCharacter` (U+007F).
    private static let typedDeleteCharacter = "\u{7F}"

    private static func commandDelete(in window: NSWindow?) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window?.windowNumber ?? 0,
            context: nil,
            characters: typedDeleteCharacter,
            charactersIgnoringModifiers: typedDeleteCharacter,
            isARepeat: false,
            keyCode: deleteKeyCode
        ))
    }

    /// No file tree has focus in the hosted app, so the real Move to Trash item is disabled and the main menu
    /// declines ⌘⌫ (`performKeyEquivalent` returns `false`: a disabled item's key equivalent is not performed).
    @Test func disabledMoveToTrashDoesNotConsumeCommandDelete() async throws {
        let items = try await MainMenuProbe.items(key: Self.deleteCharacter, modifiers: .command)
        let trash = try #require(items.first)
        let mainMenu = try #require(NSApp.mainMenu)
        trash.menu?.update()
        #expect(!trash.isEnabled)
        #expect(try !mainMenu.performKeyEquivalent(with: Self.commandDelete(in: nil)))
    }

    /// The event the menu declined reaches the focused editor: ⌘⌫ deletes from the caret to the start of the line.
    @Test func commandDeleteReachesTheEditorTextView() async throws {
        let fixture = EditorFixture()
        _ = try await fixture.openFile("keep\nremove me\n")
        let hosted = try fixture.hostedEditor()
        defer { hosted.close() }
        hosted.window.makeKeyAndOrderFront(nil)
        #expect(hosted.window.makeFirstResponder(hosted.textView))
        let endOfSecondLine = ("keep\nremove me" as NSString).length
        hosted.textView.setSelectedRange(NSRange(location: endOfSecondLine, length: 0))
        let mainMenu = try #require(NSApp.mainMenu)
        let event = try Self.commandDelete(in: hosted.window)

        #expect(!mainMenu.performKeyEquivalent(with: event))
        hosted.textView.keyDown(with: event)
        print("Editor text after ⌘⌫: \(hosted.textView.string.debugDescription)")

        #expect(hosted.textView.string == "keep\n\n")
    }
}
