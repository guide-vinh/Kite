import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 A2: which agent the sparkle starts (last used, else the default from Settings), what the default is when
/// none was chosen, and the agent menu's items for found and missing tools and for Custom.
struct AIAgentSelectionTests {
    private func selection(
        lastUsed: AIAgentChoice? = nil, storedDefault: AIAgentChoice? = nil,
        customCommand: String = AISessionCommand.defaultCommand
    ) -> AIAgentSelection {
        AIAgentSelection(lastUsed: lastUsed, storedDefault: storedDefault, customCommand: customCommand)
    }

    // MARK: Default and sparkle agent

    @Test func withNothingChosenTheSparkleStartsClaudeCode() {
        #expect(selection().defaultAgent == .claudeCode)
        #expect(selection().sparkleAgent == .claudeCode)
        #expect(AppSettings.aiDefaultAgent.defaultValue == nil)
        #expect(AppSettings.aiLastUsedAgent.defaultValue == nil)
    }

    /// A command stored before step 50 keeps starting: never chosen, a custom command makes Custom the default.
    @Test(arguments: ["kite-tool --flag", "  later-tool "])
    func aStoredCustomCommandIsTheDefaultWhenNoneWasChosen(command: String) {
        #expect(selection(customCommand: command).defaultAgent == .custom)
        #expect(selection(customCommand: command).sparkleAgent == .custom)
    }

    /// Empty, blank or Claude Code's own command is not a command of its own.
    @Test(arguments: ["", "   ", AISessionCommand.defaultCommand, " claude "])
    func claudeOrEmptyIsNotACustomCommand(command: String) {
        #expect(!AIAgentChoice.isCustomCommandSet(command))
        #expect(selection(customCommand: command).defaultAgent == .claudeCode)
    }

    @Test(arguments: AIAgentChoice.allCases)
    func theStoredDefaultWinsOverTheCustomRule(agent: AIAgentChoice) {
        #expect(selection(storedDefault: agent, customCommand: "kite-tool").defaultAgent == agent)
    }

    @Test(arguments: AIAgentChoice.allCases)
    func theLastUsedAgentWinsOverTheDefault(agent: AIAgentChoice) {
        let chosen = selection(lastUsed: agent, storedDefault: .codex, customCommand: "kite-tool")
        #expect(chosen.sparkleAgent == agent)
    }

    /// Custom without a command of its own starts Claude Code, which is what its empty field means.
    @Test func customWithoutACommandStartsClaudeCode() {
        #expect(selection(lastUsed: .custom).sparkleAgent == .claudeCode)
        #expect(selection(storedDefault: .custom, customCommand: "").sparkleAgent == .claudeCode)
    }

    @Test func eachAgentHasItsCommand() {
        let chosen = selection(customCommand: "kite-tool --flag")
        #expect(chosen.settingsValue(for: .claudeCode) == "claude")
        #expect(chosen.settingsValue(for: .codex) == "codex")
        #expect(chosen.settingsValue(for: .custom) == "kite-tool --flag")
        #expect(AIAgentChoice.claudeCode.toolName == "claude")
        #expect(AIAgentChoice.codex.toolName == "codex")
        #expect(AIAgentChoice.custom.toolName == nil)
    }

    @Test func theSelectionIsReadFromTheStore() {
        let store = FakeSettingsStore()
        store.set(.codex, for: AppSettings.aiLastUsedAgent)
        store.set(.custom, for: AppSettings.aiDefaultAgent)
        store.set("kite-tool", for: AppSettings.aiSessionCommand)
        #expect(AIAgentSelection(store: store) == selection(
            lastUsed: .codex, storedDefault: .custom, customCommand: "kite-tool"
        ))
    }

    // MARK: Menu items

    @Test func theMenuListsTheThreeAgentsInOrderWithTheSparkleAgentChecked() {
        let items = selection(lastUsed: .codex).menuItems(availability: [.claudeCode: .found, .codex: .found])
        #expect(items.map(\.agent) == [.claudeCode, .codex, .custom])
        #expect(items.map(\.isSparkleAgent) == [false, true, false])
    }

    /// A tool not found is disabled; found, undetermined or not checked yet is offered.
    @Test(arguments: [
        (AIToolAvailability?.some(.found), true), (.some(.undetermined), true), (.none, true), (
            .some(.notFound),
            false
        ),
    ])
    func aToolNotFoundIsDisabled(codex: AIToolAvailability?, enabled: Bool) {
        var availability: [AIAgentChoice: AIToolAvailability] = [.claudeCode: .found]
        availability[.codex] = codex
        let items = selection().menuItems(availability: availability)
        let item = items[1]
        #expect(item.agent == .codex)
        #expect(item.isEnabled == enabled)
        #expect(item.state == (enabled ? .available : .notFound))
        #expect(items[0].isEnabled)
    }

    @Test func customIsEnabledOnlyWhileItsCommandIsSet() {
        #expect(selection().menuItems(availability: [:])[2].state == .notSet)
        #expect(selection(customCommand: "").menuItems(availability: [:])[2].state == .notSet)
        let set = selection(customCommand: "kite-tool").menuItems(availability: [:])[2]
        #expect(set.state == .available && set.isEnabled)
    }

    @Test(arguments: [
        ("en", "Claude Code", "Codex — not found", "Custom — set it in Settings → General"),
        ("vi", "Claude Code", "Codex — không tìm thấy", "Tùy chỉnh — đặt lệnh trong Cài đặt → Chung"),
    ])
    func theItemsSayWhyTheyAreDisabled(language: String, claude: String, codex: String, custom: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let items = selection().menuItems(availability: [.codex: .notFound])
        #expect(items.map { $0.title(bundle: bundle, locale: locale) } == [claude, codex, custom])
    }
}
