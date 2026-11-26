import AppKit
import Carbon.HIToolbox
@testable import Kite
import SwiftUI
import Testing

/// Brief 49 fix round 2, S4: ⌘↑ / ⌘↓ / ⌘K in the hosted app's real main menu (same serialized suite as the other
/// preset-switching tests). With each engine's real terminal view first responder, each key reaches its item (Edit >
/// Clear Terminal, View > Previous / Next Prompt) through `NSApp.sendEvent` (target swapped for a recorder, which
/// stands in for a key project window whose focused terminal enables the items) and the view declines it, so the
/// fake PTY gets nothing. With no terminal focused (the editor), the items keep their real, disabled state and the
/// menu does not take ⌘↑ / ⌘↓: they go on to the text view, which moves its caret.
///
/// Limitation (as in `+ToolWindows`): the test host has no key project window, so the terminal half is the view's own
/// `performKeyEquivalent`; `TerminalCommandBlockTests` covers focus and status → `commandBlockAvailability`.
extension KeymapMenuLiveTests {
    /// Step 50 A11: Copy Clean (⌥⌘C, Edit) is a `.terminal` item too.
    /// KX-03: the scrollback keys (⌘PgUp / ⌘PgDn / ⌘Home / ⌘End, View) are `.terminal` items too; G11's Open Last
    /// Image in Terminal Output (⌥⌘I, View) as well.
    private static let blockActions: [ShortcutAction] = [
        .jumpToPreviousPrompt, .jumpToNextPrompt, .clearTerminal, .copyClean, .scrollbackPageUp, .scrollbackPageDown,
        .scrollbackTop, .scrollbackBottom, .openLastTerminalImage, .jumpToPreviousAgentTurn, .jumpToNextAgentTurn,
    ]
    private static let blockTitles: [ShortcutAction: String] = [
        .jumpToPreviousPrompt: "terminal.menu.previousPrompt", .jumpToNextPrompt: "terminal.menu.nextPrompt",
        .clearTerminal: "terminal.menu.clearTerminal", .copyClean: "terminal.menu.copyClean",
        .scrollbackPageUp: "terminal.menu.scrollbackPageUp", .scrollbackPageDown: "terminal.menu.scrollbackPageDown",
        .scrollbackTop: "terminal.menu.scrollbackTop", .scrollbackBottom: "terminal.menu.scrollbackBottom",
        .openLastTerminalImage: "terminal.menu.openLastImage",
        .jumpToPreviousAgentTurn: "terminal.menu.previousAgentTurn",
        .jumpToNextAgentTurn: "terminal.menu.nextAgentTurn",
    ]

    @Test(arguments: TerminalEngineChoice.allCases)
    func commandBlockKeysWithTerminalFocusReachTheirItemsAndNeverTheProgram(
        engine: TerminalEngineChoice
    ) async throws {
        let original = try await MainMenuProbe.appKeymapSettings().preset
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        for preset in [KeymapPreset.jetBrains, .kiteClassic] {
            #expect(try await switchTo(preset), "\(preset)")
            for action in Self.blockActions {
                let shortcut = try #require(ShortcutRegistry.keymap(for: preset).shortcut(for: action))
                let item = try MainMenuProbe.upToDateItem(for: shortcut)
                let key = try #require(Self.blockTitles[action])
                #expect(item.title == String(localized: String.LocalizationValue(key), table: "Terminal"))
                let recorder = MenuActionRecorder()
                let restore = recorder.swap(into: item)
                try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
                restore()
                #expect(recorder.calls == 1, "\(preset) \(action): \(shortcut.displayText())")
                #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)))
            }
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
        #expect(try await switchTo(original))
    }

    @Test func withTheEditorFocusedTheMenuLeavesCommandArrowsToIt() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false // ARC owns it; `close()` must not release it a second time.
        defer { window.close() }
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        textView.string = "first\nsecond\nthird\n"
        window.contentView = textView
        // Never made key: other hosted suites run in parallel and keep their own window key (focus tests).
        #expect(window.makeFirstResponder(textView))
        let mainMenu = try #require(NSApp.mainMenu)
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let middle = ("first\nsec" as NSString).length
        for (action, arrow, keyCode, expected) in [
            (ShortcutAction.jumpToPreviousPrompt, NSUpArrowFunctionKey, kVK_UpArrow, 0),
            (.jumpToNextPrompt, NSDownArrowFunctionKey, kVK_DownArrow, (textView.string as NSString).length),
        ] {
            let shortcut = try #require(keymap.shortcut(for: action))
            let item = try MainMenuProbe.upToDateItem(for: shortcut)
            #expect(!item.isEnabled, "\(action): no terminal has focus")
            #expect(try !mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)), "\(action)")
            textView.setSelectedRange(NSRange(location: middle, length: 0))
            let typed = String(utf16CodeUnits: [unichar(arrow)], count: 1)
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [.command, .numericPad, .function],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: typed, charactersIgnoringModifiers: typed, isARepeat: false, keyCode: UInt16(keyCode)
            ))
            #expect(!textView.performKeyEquivalent(with: event))
            textView.keyDown(with: event)
            #expect(textView.selectedRange().location == expected, "\(action): the editor moved its caret")
        }
    }
}
