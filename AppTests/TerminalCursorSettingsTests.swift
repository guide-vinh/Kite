import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings → Terminal → Cursor (brief 50 W3): typed keys with their defaults in `AppSettings`, the shared model stores
/// every change, new tabs start with the cursor, and one change reaches every open session of every window at once.
@MainActor
struct TerminalCursorSettingsTests {
    private static let underlineSteady = TerminalCursorSetting(shape: .underline, blinks: false)
    /// The Cursor group's keys in the Settings table (`SettingsLocalizationTests` checks the table holds exactly the
    /// known keys, each with an EN and a VI value).
    nonisolated static let localizationKeys: Set<String> = [
        "settings.terminal.cursor", "settings.terminal.cursor.shape", "settings.terminal.cursor.shape.hint",
        "settings.terminal.cursor.shape.block", "settings.terminal.cursor.shape.bar",
        "settings.terminal.cursor.shape.underline", "settings.terminal.cursor.blink",
        "settings.terminal.cursor.blink.hint",
    ]

    @Test func defaultsAreABlinkingBlock() {
        #expect(AppSettings.terminalCursorShape.defaultValue == .block)
        #expect(AppSettings.terminalCursorBlinks.defaultValue)
        let fixture = TerminalTestFixture()
        #expect(fixture.makeAppearanceSettings().terminalCursor == .default)
    }

    @Test func changesAreStoredAndReadBack() {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        settings.terminalCursorShape = .bar
        settings.terminalCursorBlinks = false
        #expect(fixture.settings.value(for: AppSettings.terminalCursorShape) == .bar)
        #expect(!fixture.settings.value(for: AppSettings.terminalCursorBlinks))
        let reread = fixture.makeAppearanceSettings()
        #expect(reread.terminalCursor == TerminalCursorSetting(shape: .bar, blinks: false))
    }

    @Test func theSettingsPaneEditsTheSharedModel() {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let pane = TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister())
        #expect(pane.cursorShapeChoices == [.block, .bar, .underline])
        pane.cursorShape = .underline
        pane.cursorBlinks = false
        #expect(settings.terminalCursor == Self.underlineSteady)
        #expect(pane.cursorShape == .underline && !pane.cursorBlinks)
    }

    @Test func aChangeReachesEveryOpenSessionAndNewTabsStartWithIt() async {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        var windows: [TerminalTabsViewModel] = []
        for _ in 0 ..< 2 {
            let viewModel = await fixture.makeActivatedViewModel(appearance: settings)
            viewModel.newTab()
            windows.append(viewModel)
        }
        let sessions = fixture.sessionProvider.sessions
        #expect(sessions.count == 4)
        #expect(fixture.sessionProvider.configurations.allSatisfy { $0.cursor == .default })

        settings.terminalCursorShape = .underline
        settings.terminalCursorBlinks = false

        #expect(await Poll.until { sessions.allSatisfy { $0.appliedCursors.last == Self.underlineSteady } })
        #expect(fixture.sessionProvider.sessions.count == 4) // Nothing recreated.
        windows[0].newTab()
        #expect(fixture.sessionProvider.configurations.last?.cursor == Self.underlineSteady)
    }

    /// The Blink cursor hint reads naturally in Vietnamese, with no English "focus" in it (brief VINITS).
    @Test func theBlinkHintIsInPlainVietnamese() throws {
        func hint(_ language: String) throws -> String {
            try LocalizationBundle.bundle(for: language)
                .localizedString(forKey: "settings.terminal.cursor.blink.hint", value: nil, table: "Settings")
        }
        #expect(try hint("en") == "Steady with Reduce Motion or when the terminal is not focused")
        let vietnamese = try hint("vi")
        #expect(vietnamese == "Không nhấp nháy khi bật Giảm chuyển động hoặc khi bạn đang làm việc ngoài terminal")
        #expect(!vietnamese.localizedCaseInsensitiveContains("focus"))
    }
}
