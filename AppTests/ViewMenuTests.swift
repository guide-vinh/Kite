import AppKit
@testable import Kite
import Testing

/// View > Bigger (⌘+, and ⌘= through the hidden alias), Smaller (⌘−) and Actual Size (⌘0): unique in
/// `ShortcutRegistry` and in the hosted app's real main menu (no SwiftUI default item uses ⌘0), all in one menu, and
/// a ⌘= key event reaches the alias's action through `NSApp.mainMenu.performKeyEquivalent`.
@MainActor
struct ViewMenuTests {
    /// Records that the alias's action was sent (stands in for its real target during the key-event test).
    private final class ActionRecorder: NSObject, NSMenuItemValidation {
        private(set) var calls = 0

        @objc func record(_: Any?) {
            calls += 1
        }

        func validateMenuItem(_: NSMenuItem) -> Bool {
            true
        }
    }

    @Test(arguments: [
        (ShortcutAction.codeFontBigger, Shortcut(key: "+", modifiers: [.command])),
        (ShortcutAction.codeFontBiggerAlternate, Shortcut(key: "=", modifiers: [.command])),
        (ShortcutAction.codeFontSmaller, Shortcut(key: "-", modifiers: [.command])),
        (ShortcutAction.codeFontActualSize, Shortcut(key: "0", modifiers: [.command])),
    ])
    func zoomShortcutsAreUniqueInTheRegistry(action: ShortcutAction, expected: Shortcut) {
        #expect(ShortcutRegistry.shortcut(for: action) == expected)
        #expect(ShortcutAction.allCases.filter { ShortcutRegistry.shortcut(for: $0) == expected } == [action])
    }

    /// Exactly one item per zoom key in the real main menu, titled from the string catalog, in one menu.
    @Test func eachZoomKeyHasExactlyOneMenuItem() async throws {
        let bigger = try await MainMenuProbe.items(key: "+", modifiers: .command)
        let smaller = try await MainMenuProbe.items(key: "-", modifiers: .command)
        let actualSize = try await MainMenuProbe.items(key: "0", modifiers: .command)
        let alias = try await MainMenuProbe.items(key: "=", modifiers: .command)
        #expect(bigger.count == 1)
        #expect(smaller.count == 1)
        #expect(actualSize.count == 1, "⌘0 items: \(actualSize.map(\.title))")
        #expect(alias.count == 1)
        #expect(bigger.first?.title == String(localized: "menu.view.bigger"))
        #expect(smaller.first?.title == String(localized: "menu.view.smaller"))
        #expect(actualSize.first?.title == String(localized: "menu.view.actualSize"))
        let menu = try #require(bigger.first?.menu)
        #expect(smaller.first?.menu === menu)
        #expect(actualSize.first?.menu === menu)
        #expect(alias.first?.menu === menu)
    }

    /// The ⌘= item is the hidden alias right after Bigger, still matched as a key equivalent while hidden.
    @Test func aliasIsHiddenAfterBigger() async throws {
        let alias = try #require(try await MainMenuProbe.items(key: "=", modifiers: .command).first)
        #expect(alias.identifier == CodeFontBiggerAlias.identifier)
        #expect(alias.isHidden)
        #expect(alias.allowsKeyEquivalentWhenHidden)
        let menu = try #require(alias.menu)
        let index = menu.index(of: alias)
        #expect(index > 0)
        #expect(menu.items[index - 1].keyEquivalent == "+")
    }

    /// A ⌘= key-down offered to the main menu (as AppKit does before the focused view sees it) is handled by the
    /// alias item: its action is sent. The real target is swapped for a recorder during the event, so the hosted
    /// app's settings are not changed.
    @Test func commandEqualsReachesTheAliasThroughTheMainMenu() async throws {
        let alias = try #require(try await MainMenuProbe.items(key: "=", modifiers: .command).first)
        let mainMenu = try #require(NSApp.mainMenu)
        let recorder = ActionRecorder()
        let (target, action) = (alias.target, alias.action)
        alias.target = recorder
        alias.action = #selector(ActionRecorder.record(_:))
        defer {
            alias.target = target
            alias.action = action
        }
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            characters: "=",
            charactersIgnoringModifiers: "=",
            isARepeat: false,
            keyCode: 24
        ))

        #expect(mainMenu.performKeyEquivalent(with: event))
        #expect(recorder.calls == 1)
    }

    /// ⌘+ typed as on a US layout (Shift-=, characters "+") reaches the SwiftUI Bigger item through the main menu
    /// (its target is swapped for a recorder during the event, as above).
    @Test func commandPlusReachesBiggerThroughTheMainMenu() async throws {
        let bigger = try #require(try await MainMenuProbe.items(key: "+", modifiers: .command).first)
        let mainMenu = try #require(NSApp.mainMenu)
        let recorder = ActionRecorder()
        let (target, action) = (bigger.target, bigger.action)
        bigger.target = recorder
        bigger.action = #selector(ActionRecorder.record(_:))
        defer {
            bigger.target = target
            bigger.action = action
        }
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .shift],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            characters: "+",
            charactersIgnoringModifiers: "+",
            isARepeat: false,
            keyCode: 24
        ))

        #expect(mainMenu.performKeyEquivalent(with: event))
        #expect(recorder.calls == 1)
    }

    /// The alias's own action makes the code font bigger, and it validates like Bigger (disabled at the max).
    @Test func aliasActionMakesTheCodeFontBigger() {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let alias = CodeFontBiggerAlias(appearance: settings)
        #expect(alias.validateMenuItem(alias.item))
        alias.makeCodeFontBigger(nil)
        #expect(settings.terminalFontSize == Layout.terminalDefaultFontSize + Limits.codeFontZoomStep)
        #expect(settings.editorFontSize == Layout.editorDefaultFontSize + Limits.codeFontZoomStep)
        settings.terminalFontSize = Limits.maxCodeFontSize
        #expect(!alias.validateMenuItem(alias.item))
    }

    /// Installing puts the alias right after Bigger once; installing again (every app update) changes nothing, and a
    /// rebuilt menu gets it back.
    @Test func installIsIdempotentAndSurvivesARebuiltMenu() {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let alias = CodeFontBiggerAlias(appearance: settings)
        let (mainMenu, view) = Self.menuWithBigger()
        #expect(alias.install(in: mainMenu))
        #expect(alias.install(in: mainMenu))
        #expect(view.items.count == 3)
        #expect(view.index(of: alias.item) == 1)

        let (rebuilt, rebuiltView) = Self.menuWithBigger()
        #expect(alias.install(in: rebuilt))
        #expect(rebuiltView.index(of: alias.item) == 1)
        #expect(!view.items.contains(alias.item))
        #expect(!alias.install(in: NSMenu()), "no Bigger item: nothing to attach to")
    }

    /// A main menu with a View submenu holding Bigger (⌘+) and Smaller (⌘−).
    private static func menuWithBigger() -> (NSMenu, NSMenu) {
        let mainMenu = NSMenu()
        let view = NSMenu()
        view.addItem(NSMenuItem(title: "Bigger", action: nil, keyEquivalent: "+"))
        view.addItem(NSMenuItem(title: "Smaller", action: nil, keyEquivalent: "-"))
        let viewItem = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        viewItem.submenu = view
        mainMenu.addItem(viewItem)
        return (mainMenu, view)
    }
}
