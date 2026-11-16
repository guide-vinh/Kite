import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings > General > AI Session > Default agent (step 50 A2): shows the default in effect, stores a choice, and a
/// change forgets the last-used agent so the sparkle starts the new default; a re-read writes nothing.
@MainActor
struct GeneralSettingsDefaultAgentTests {
    /// The Settings table keys this step adds (`SettingsLocalizationTests` checks the whole table).
    nonisolated static let localizationKeys: Set<String> = ["settings.general.aiSession.defaultAgent"]

    private let store = FakeSettingsStore()

    @Test func itShowsClaudeCodeWhenNothingWasChosen() {
        #expect(GeneralSettingsViewModel(store: store).defaultAgent == .claudeCode)
    }

    @Test func aCommandStoredBeforeShowsCustom() {
        store.set("kite-tool --flag", for: AppSettings.aiSessionCommand)
        #expect(GeneralSettingsViewModel(store: store).defaultAgent == .custom)
    }

    @Test func aChoiceIsStoredAndForgetsTheLastUsedAgent() {
        store.set(.custom, for: AppSettings.aiLastUsedAgent)
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.defaultAgent = .codex
        #expect(store.value(for: AppSettings.aiDefaultAgent) == .codex)
        #expect(store.value(for: AppSettings.aiLastUsedAgent) == nil)
        #expect(AIAgentSelection(store: store).sparkleAgent == .codex)
    }

    /// `refresh()` shows a change made elsewhere without storing it or touching the last-used agent.
    @Test func refreshReadsWithoutWriting() {
        let viewModel = GeneralSettingsViewModel(store: store)
        store.set(.codex, for: AppSettings.aiLastUsedAgent)
        store.set(.custom, for: AppSettings.aiDefaultAgent)
        viewModel.refresh()
        #expect(viewModel.defaultAgent == .custom)
        #expect(store.value(for: AppSettings.aiLastUsedAgent) == .codex)
    }

    @Test(arguments: [("en", "Default agent", "Custom command"), ("vi", "Tác tử mặc định", "Lệnh tùy chỉnh")])
    func theRowsSayWhatTheyAre(language: String, row: String, field: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let title = bundle.localizedString(
            forKey: "settings.general.aiSession.defaultAgent",
            value: nil,
            table: "Settings"
        )
        #expect(title == row)
        #expect(bundle
            .localizedString(forKey: "settings.general.aiSession.field", value: nil, table: "Settings") == field)
        let titles = AIAgentChoice.allCases.map { $0.title(bundle: bundle, locale: Locale(identifier: language)) }
        #expect(titles == ["Claude Code", "Codex", language == "en" ? "Custom" : "Tùy chỉnh"])
    }
}
