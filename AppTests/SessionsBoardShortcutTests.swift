import AppKit
@testable import Kite
import Testing

/// G3, FR-TERM-91/92: ⌃⌥⌘S "AI Sessions" and ⌃⌥⌘N "Next Session That Needs You", the same keys in both presets, no
/// conflict, not reserved, one Window menu item each, localized; with nothing waiting the next item is disabled and its
/// title says why; a focused terminal view declines both keys (so the menu gets them) and receives no bytes. ⌘↩, the
/// card's Review key, is otherwise only Commit (Changes list alone).
@MainActor
@Suite(.serialized)
struct SessionsBoardShortcutTests {
    private static let board = Shortcut(key: "s", modifiers: [.control, .option, .command])
    private static let next = Shortcut(key: "n", modifiers: [.control, .option, .command])

    @Test(arguments: KeymapPreset.allCases)
    func bothKeysInBothPresetsWithoutConflict(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for (action, key) in [(ShortcutAction.showSessionsBoard, Self.board), (.nextSessionNeedingYou, Self.next)] {
            #expect(keymap.shortcut(for: action) == key)
            #expect(ShortcutRegistry.context(of: action) == .global)
            #expect(keymap.bindings.filter { $0.shortcut == key }.map(\.action) == [action])
            #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(key))
        }
        #expect(keymap.conflicts().isEmpty)
        // ⌘↩ is the card's own key; in the keymap it is only Commit, which acts in the Changes list alone.
        let commandReturn = keymap.bindings.filter { $0.shortcut == ShortcutRegistry.sessionsBoardReview }
        #expect(commandReturn.map(\.action) == [.commit])
        #expect(ShortcutRegistry.context(of: .commit) == .changes)
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.showSessionsBoard.title(bundle: english) == "AI Sessions")
        #expect(ShortcutAction.showSessionsBoard.title(bundle: vietnamese) == "Các phiên AI")
        #expect(ShortcutAction.nextSessionNeedingYou.title(bundle: english) == "Next Session That Needs You")
        #expect(ShortcutAction.nextSessionNeedingYou.title(bundle: vietnamese) == "Phiên tiếp theo cần bạn")
        #expect(SessionsBoardText.noneNeedsYou(bundle: english) == "No Session Needs You")
        #expect(SessionsBoardText.noneNeedsYou(bundle: vietnamese) == "Không có phiên nào cần bạn")
    }

    @Test func oneWindowMenuItemEachBesideSwitchProject() async throws {
        let switcher = try #require(try await MainMenuProbe.items(key: "p", modifiers: [.control, .command]).first)
        for key in [Self.board, Self.next] {
            let items = try await MainMenuProbe.items(for: key)
            #expect(items.count == 1, "\(key.displayText()): \(items.map(\.title))")
            #expect(items.first?.menu === switcher.menu, "\(key.displayText()) sits in the Window menu")
        }
    }

    /// The test host has no project window and no AI session: AI Sessions is disabled, and Next says nothing waits.
    @Test func withoutAWindowOrAWaitingSessionBothAreDisabledAndNextSaysWhy() throws {
        #expect(try !MainMenuProbe.upToDateItem(for: Self.board).isEnabled)
        let next = try MainMenuProbe.upToDateItem(for: Self.next)
        #expect(!next.isEnabled)
        #expect(next.title == SessionsBoardText.noneNeedsYou())
    }

    /// With each engine's real terminal view focused, both keys are declined by the view (the main menu gets them)
    /// and no byte reaches the shell.
    @Test(arguments: TerminalEngineChoice.allCases)
    func aFocusedTerminalDeclinesBothKeys(engine: TerminalEngineChoice) throws {
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        for key in [Self.board, Self.next] {
            #expect(try !terminal.view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: key)))
        }
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
    }
}
