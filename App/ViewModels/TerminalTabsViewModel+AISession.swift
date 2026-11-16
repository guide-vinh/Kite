import CoreKit
import Foundation

/// New AI Session: a new terminal tab in the project root that types the AI command-line tool at the shell's first
/// prompt, inside the user's shell, so the tab stays a usable shell when the tool exits. Detection (the sparkle, the
/// rail) is `+Claude`'s. Which agent starts (step 50 A2): the sparkle, the shortcut and the menu item start the
/// last-used agent (`AIAgentSelection.sparkleAgent`); the sparkle's menu starts the one picked and remembers it
/// (`+AgentPicker`).
///
/// The Settings values are the only source of the typed line (brief 40 "Safety"): Claude Code's and Codex's fixed
/// commands, or the custom command. Order (UX1-10): validate, open the tab at once with the command held, then check
/// the tool alongside. Found or undetermined releases the command (typed at the first prompt, or at once if that came
/// already); not found drops it, so nothing is typed, and shows the notice.
extension TerminalTabsViewModel {
    /// `true` while a New AI Session's tool check runs (the button's help text names the tool).
    var isCheckingAITool: Bool {
        !aiToolsBeingChecked.isEmpty
    }

    /// The tool of the latest check still running; `nil` when none runs.
    var aiToolBeingChecked: String? {
        aiToolsBeingChecked.last
    }

    /// Whether the button and the menu item are enabled: a tab can open. A running check does not disable them: the
    /// tab is already open, and a second trigger opens a second one at once.
    var canStartAISession: Bool {
        canCreateTab
    }

    /// The menu item, the button and the shortcut: the last-used agent (`agent == nil`), or `agent`.
    func newAISession(agent: AIAgentChoice? = nil) {
        Task {
            await startAISession(agent: agent)
        }
    }

    /// Does nothing while new tabs cannot be opened. While git runs, the trigger waits for it, as ⌘T does (UX1-18,
    /// review B-m4). Returns once the tool check has answered (tests await it); the tab is open before the check
    /// starts. `agent`: the one to start; `nil` reads the last-used agent from Settings now.
    func startAISession(agent: AIAgentChoice? = nil) async {
        guard canStartAISession else {
            return
        }
        aiSessionNotice = nil
        let selection = AIAgentSelection(store: aiSession.settings)
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: selection.settingsValue(for: agent ?? selection.sparkleAgent))
        } catch {
            showAISessionNotice(.invalidCommand(message: error.localizedDescription))
            onUserOpenedTab?() // No tab opens, but a hidden panel must come up to show why.
            return
        }
        guard makeRoomForUserTab() else {
            deferUserTab { [weak self] in self?.newAISession(agent: agent) }
            return
        }
        guard openTab(workingDirectory: nil, startupCommand: command.line) else {
            return
        }
        onUserOpenedTab?()
        guard let name = command.toolNameToCheck, let environment, let tab = selectedTab, let session = tab.session
        else {
            return // Undetermined: the shell decides what the line runs; it is typed as usual.
        }
        // Same main-actor turn as the start: no prompt can have been seen yet, so nothing is typed before the answer.
        session.holdStartupCommand()
        let isFound = await toolAvailability(of: name, in: environment) != .notFound
        session.releaseStartupCommand(typing: isFound)
        // Not for a tab closed meanwhile (nor a closed window): the notice would explain a tab that is gone.
        if !isFound, !isClosed, tabs.contains(where: { $0.id == tab.id }) {
            showAISessionNotice(.toolNotFound(name: name))
        }
    }

    func dismissAISessionNotice() {
        aiSessionNotice = nil
    }

    /// The check (at most the locator's timeout, its answer cached per environment by the locator) runs while the tab
    /// is already open; the help text names the tool meanwhile.
    private func toolAvailability(of name: String, in environment: ShellEnvironment) async -> AIToolAvailability {
        aiToolsBeingChecked.append(name)
        defer {
            if let index = aiToolsBeingChecked.firstIndex(of: name) {
                aiToolsBeingChecked.remove(at: index)
            }
        }
        let answer = await aiSession.toolLocator.availability(of: name, in: environment)
        noteAvailability(answer, ofTool: name)
        return answer
    }

    private func showAISessionNotice(_ notice: AISessionNotice) {
        aiSessionNotice = notice
        aiSession.announcer.announce(notice.text())
    }
}
