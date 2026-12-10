import CoreKit
import Foundation

/// The sparkle's agent menu (step 50 A2, Supervisor decision 5): Claude Code, Codex and Custom, an agent the login
/// shell cannot run shown disabled with "not found" (`AIToolLocating`, cached per environment by the locator), Custom
/// enabled while its command is set. Picking one starts it and makes it the last-used agent
/// (`AppSettings.aiLastUsedAgent`), which the sparkle and the New AI Session shortcut then start.
extension TerminalTabsViewModel {
    /// The selection the sparkle and the menu show: as last read (`refreshAgentSelection()`), else read now.
    var agentSelection: AIAgentSelection {
        agentPicker.selection ?? AIAgentSelection(store: aiSession.settings)
    }

    /// The agent one click on the sparkle starts.
    var sparkleAgent: AIAgentChoice {
        agentSelection.sparkleAgent
    }

    /// The menu's items, in order.
    var agentMenuItems: [AIAgentMenuItem] {
        agentSelection.menuItems(availability: agentPicker.availability)
    }

    /// A menu item: starts `agent` and remembers it as the last-used agent. Ignored for an item shown disabled.
    func pickAgent(_ agent: AIAgentChoice) {
        guard agentMenuItems.first(where: { $0.agent == agent })?.isEnabled == true, canStartAISession else {
            return
        }
        aiSession.settings.set(agent, for: AppSettings.aiLastUsedAgent)
        refreshAgentSelection()
        newAISession(agent: agent)
    }

    /// Re-reads the Settings values (a change in Settings → General applies to the sparkle's tooltip and checkmark).
    /// Cheap: three stored values; only a change is written.
    func refreshAgentSelection() {
        let selection = AIAgentSelection(store: aiSession.settings)
        if agentPicker.selection != selection {
            agentPicker.selection = selection
        }
    }

    /// Asks the login shell about each agent with a tool (the strip appearing, the pointer coming to the sparkle).
    /// Does nothing before the environment is ready. The locator answers from a file check on `PATH`, or from its
    /// cached probe, so a repeat is cheap.
    func refreshAgentAvailability() async {
        refreshAgentSelection()
        guard let environment else {
            return
        }
        for agent in AIAgentChoice.allCases {
            guard let tool = agent.toolName else {
                continue
            }
            let answer = await aiSession.toolLocator.availability(of: tool, in: environment)
            noteAvailability(answer, ofTool: tool)
        }
    }

    /// Records the answer for the agent whose tool is `tool` (also from a New AI Session's own check).
    func noteAvailability(_ answer: AIToolAvailability, ofTool tool: String) {
        for agent in AIAgentChoice.allCases where agent.toolName == tool && agentPicker.availability[agent] != answer {
            agentPicker.availability[agent] = answer
        }
    }
}
