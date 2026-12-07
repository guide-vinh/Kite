import CoreKit
import Foundation

/// New AI Session: a new terminal tab in the project root that types the AI command-line tool at the shell's first
/// prompt, inside the user's shell, so the tab stays a usable shell when the tool exits. Detection (the sparkle, the
/// rail) is `+Claude`'s. Which agent starts (step 50 A2): the sparkle, the shortcut and the menu item start the
/// last-used agent (`AIAgentSelection.sparkleAgent`); the sparkle's menu starts the one picked and remembers it
/// (`+AgentPicker`). Claude Code starts as `claude --name <project folder>` while Settings → General says so (step 52),
/// so the coordinator (`+Coordinator`) finds each project's session.
///
/// The Settings values are the only source of the typed line (brief 40 "Safety"): Claude Code's and Codex's fixed
/// commands (Claude Code's with the quoted session name), or the custom command. Order (UX1-10): validate, open the tab
/// at once with the command held, then check the tool alongside. Found or undetermined releases the command (typed at
/// the first prompt, or at once if that came already); not found drops it, so nothing is typed, and shows the notice.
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

    /// The names Kite started Claude Code with in this workspace's open tabs.
    var liveClaudeSessionNames: Set<String> {
        Set(tabs.compactMap(\.claudeSessionName))
    }

    /// The menu item, the button and the shortcut: the last-used agent (`agent == nil`), or `agent`.
    func newAISession(agent: AIAgentChoice? = nil, sessionName: String? = nil) {
        Task {
            await startAISession(agent: agent, sessionName: sessionName)
        }
    }

    /// Does nothing while new tabs cannot be opened. While git runs, the trigger waits for it, as ⌘T does (UX1-18,
    /// review B-m4). Returns once the tool check has answered (tests await it); the tab is open before the check
    /// starts. `agent`: the one to start; `nil` reads the last-used agent from Settings now. `sessionName`: Claude
    /// Code's session name as given (the Coordinator dashboard's Start Supervisor, from `projects.md`), used as is
    /// whatever Settings says about naming; `nil`, or a name that cannot be typed, names it by the folder's rule.
    func startAISession(agent: AIAgentChoice? = nil, sessionName requested: String? = nil) async {
        guard canStartAISession else {
            return
        }
        aiSessionNotice = nil
        let selection = AIAgentSelection(store: aiSession.settings)
        let chosen = agent ?? selection.sparkleAgent
        let name = sessionName(for: chosen, requested: requested)
        let value = name.map { ClaudeLaunchLine.line(name: $0) } ?? selection.settingsValue(for: chosen)
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: value)
        } catch {
            showAISessionNotice(.invalidCommand(error))
            onUserOpenedTab?() // No tab opens, but a hidden panel must come up to show why.
            return
        }
        await runAISession(command, sessionName: name, recordsUsage: chosen != .custom) { [weak self] in
            self?.newAISession(agent: agent, sessionName: requested)
        }
    }

    func dismissAISessionNotice() {
        aiSessionNotice = nil
    }

    /// The hold / tool check / type flow of every AI session (New AI Session, and the coordinator's `+Coordinator`):
    /// opens the tab with `command` held, tagged `sessionName`, checks the tool alongside, then types or drops the
    /// line. While git runs, `retry` runs when it ends (UX1-18). Reads and writes no agent choice.
    /// `recordsUsage`: one of Kite's own lines, which may get the status line recorder (`+ClaudeLaunch`), prepared
    /// beside the tool check.
    func runAISession(
        _ command: AISessionCommand, sessionName: String?, recordsUsage: Bool, retry: @escaping @MainActor () -> Void
    ) async {
        guard makeRoomForUserTab() else {
            deferUserTab(retry)
            return
        }
        guard let tab = openTab(workingDirectory: nil, startupCommand: command.line) else {
            return
        }
        tab.claudeSessionName = sessionName
        tab.isAwaitingAgent = true
        tabsDidChange() // The tab's record carries the session name (step 52) from now on.
        onUserOpenedTab?()
        // The session baseline starts with the tab (FR-GIT-21); the command waits for it up to the hold limit.
        let baseline = startSessionBaseline(for: tab, afterStart: false)
        guard let name = command.toolNameToCheck, let environment, let session = tab.session else {
            // Undetermined: the shell decides what the line runs; it is typed as usual, after the baseline.
            if let baseline, let session = tab.session {
                session.holdStartupCommand()
                await waitForSessionBaseline(baseline)
                session.releaseStartupCommand(typing: true)
            }
            return
        }
        // Same main-actor turn as the start: no prompt can have been seen yet, so nothing is typed before the answer.
        session.holdStartupCommand()
        async let launched = recordsUsage
            ? recordingUsage(command, folder: projectRoot, environment: environment) : command
        let isFound = await toolAvailability(of: name, in: environment) != .notFound
        if isFound {
            await waitForSessionBaseline(baseline)
            await session.replaceStartupCommand(with: launched.line)
        }
        session.releaseStartupCommand(typing: isFound)
        if !isFound {
            dropSessionBaseline(of: tab, hold: baseline) // No agent runs: nothing to review.
            tab.claudeSessionName = nil // Nothing runs under that name: a later start must not select or skip it.
            tab.isAwaitingAgent = false
            tabsDidChange()
        }
        // Not for a tab closed meanwhile (nor a closed window): the notice would explain a tab that is gone.
        if !isFound, !isClosed, tabs.contains(where: { $0.id == tab.id }) {
            showAISessionNotice(.toolNotFound(name: name))
        }
    }

    func showAISessionNotice(_ notice: AISessionNotice) {
        aiSessionNotice = notice
        aiSession.announcer.announce(notice.text())
    }

    /// Claude Code's session name for a new tab (step 52): the project folder's name (`ClaudeSessionName`; with its
    /// parent folder's when another open project's folder has the same name, HUB-C), numbered
    /// while a live tab of this workspace has it. `nil` for Codex and Custom (even a Custom `claude`), while Settings →
    /// General turns naming off, or when the folder's name leaves nothing that can be typed (`ShellWord`): the line is
    /// then the plain command. The coordinator's name is always taken, so a project folder named like it is numbered.
    /// A `requested` name that can be typed is Claude Code's name as is (the Coordinator messages it by that name).
    private func sessionName(for agent: AIAgentChoice, requested: String?) -> String? {
        if agent == .claudeCode, let requested, ShellWord.quoted(requested) != nil {
            return requested
        }
        guard agent == .claudeCode, aiSession.settings.value(for: AppSettings.aiNamesClaudeSessions),
              let base = ClaudeSessionName.base(project: projectRoot, among: aiSession.openProjects()),
              ShellWord.quoted(base) != nil
        else {
            return nil
        }
        return ClaudeSessionName.distinct(base, taken: liveClaudeSessionNames.union([CoordinatorHub.sessionName]))
    }

    /// The check (at most the locator's timeout, its answer cached per environment by the locator) runs while the tab
    /// is already open; the help text names the tool meanwhile.
    func toolAvailability(of name: String, in environment: ShellEnvironment) async -> AIToolAvailability {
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
}
