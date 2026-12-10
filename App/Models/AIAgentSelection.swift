import CoreKit

/// Which agent the sparkle, the New AI Session shortcut and the menu item start (step 50 A2, Supervisor decision 5),
/// from the three stored values: the last-used agent, the default agent and the custom command. Pure
/// (`AIAgentSelectionTests`).
struct AIAgentSelection: Sendable, Equatable {
    /// `AppSettings.aiLastUsedAgent`.
    let lastUsed: AIAgentChoice?
    /// `AppSettings.aiDefaultAgent`.
    let storedDefault: AIAgentChoice?
    /// `AppSettings.aiSessionCommand`, raw.
    let customCommand: String

    init(lastUsed: AIAgentChoice?, storedDefault: AIAgentChoice?, customCommand: String) {
        self.lastUsed = lastUsed
        self.storedDefault = storedDefault
        self.customCommand = customCommand
    }

    /// Read from `store` now (each trigger reads again, so a Settings change applies to the next start).
    init(store: any SettingsStore) {
        self.init(
            lastUsed: store.value(for: AppSettings.aiLastUsedAgent),
            storedDefault: store.value(for: AppSettings.aiDefaultAgent),
            customCommand: store.value(for: AppSettings.aiSessionCommand)
        )
    }

    /// Whether the custom command is set (`AIAgentChoice.isCustomCommandSet`).
    var isCustomCommandSet: Bool {
        AIAgentChoice.isCustomCommandSet(customCommand)
    }

    /// The default agent Settings shows: the stored one, or (never chosen) Custom while a custom command is set (a
    /// command stored before step 50 keeps starting), else Claude Code.
    var defaultAgent: AIAgentChoice {
        storedDefault ?? (isCustomCommandSet ? .custom : .claudeCode)
    }

    /// The agent the sparkle starts: the last-used one, else the default. Custom without a command of its own starts
    /// Claude Code, which is what its empty field means.
    var sparkleAgent: AIAgentChoice {
        let agent = lastUsed ?? defaultAgent
        return agent == .custom && !isCustomCommandSet ? .claudeCode : agent
    }

    /// The settings value `agent`'s line is built from (`AISessionCommand(settingsValue:)`).
    func settingsValue(for agent: AIAgentChoice) -> String {
        agent.settingsValue(customCommand: customCommand)
    }

    /// The sparkle menu's items in order (Claude Code, Codex, Custom). `availability` is the login shell's answer per
    /// agent (`TerminalTabsViewModel.agentAvailability`); an agent not asked yet is offered.
    func menuItems(availability: [AIAgentChoice: AIToolAvailability]) -> [AIAgentMenuItem] {
        AIAgentChoice.allCases.map { agent in
            let state: AIAgentMenuItem.State = switch agent {
            case .claudeCode, .codex:
                availability[agent] == .notFound ? .notFound : .available
            case .custom:
                isCustomCommandSet ? .available : .notSet
            }
            return AIAgentMenuItem(agent: agent, state: state, isSparkleAgent: agent == sparkleAgent)
        }
    }
}
