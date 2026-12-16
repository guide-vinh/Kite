import CoreKit
import Foundation

/// Resume after quit (G4, FR-TERM-94, FR-TERM-95). Each tab remembers the AI session running in it
/// (`TerminalTab.runningAgent`: the kind from the probe rounds, `+Claude`; the id from the tool's own files,
/// `+AgentFacts`, FR-TERM-89), written with the tab's record whenever it changes. A restored tab whose record names
/// one offers **Resume** in a slim bar under its terminal (`TerminalResumeBarView`); nothing starts on its own.
///
/// Resume types `claude --resume <id>` / `codex resume <id>` (`AgentResumeLine`: the id through `ShellWord`, the
/// tool's picker when the id is missing or invalid); Terminal → Resume AI Session… types the picker in the selected
/// tab. Both go through `typeAgentLine` (`+AgentLine`): the shell must be idle and the tool found first, and the
/// session takes a fresh baseline (FR-GIT-21). A G2 baseline is never restored.
extension TerminalTabsViewModel {
    /// The Resume offer the tab `id` shows now: its record's session while its shell runs, no agent runs there and
    /// the user has not resumed or dismissed it; `nil` otherwise.
    func resumeOffer(ofTab id: UUID) -> TerminalAgentResume? {
        guard let tab = tabs.first(where: { $0.id == id }), let offer = tab.resumeOffer, tab.isRunning,
              agentKind(ofTab: id) == nil
        else {
            return nil
        }
        return offer
    }

    /// The offer bar's Resume: types the offered session's line in the tab `id`; the offer goes once it is typed.
    func resume(tabID id: UUID) async {
        guard let tab = tabs.first(where: { $0.id == id }), let offer = resumeOffer(ofTab: id) else {
            return
        }
        await typeResumeLine(await resumeLine(of: offer), in: tab)
    }

    /// `offer`'s line with only the `--add-dir` folders that are still folders (RCRESUME); the others are left out and
    /// counted in the log, never named.
    func resumeLine(of offer: TerminalAgentResume) async -> String {
        let folders = offer.launch.additionalDirectories
        guard !folders.isEmpty else {
            return offer.line
        }
        let exists = memory?.folderExists ?? { url in await TerminalTabsMemory.directoryExists(url) }
        var kept: Set<URL> = []
        for folder in folders where await exists(folder) {
            kept.insert(folder)
        }
        if kept.count < folders.count {
            logger.info("Resume leaves out \(folders.count - kept.count) --add-dir folders that are gone")
        }
        return offer.with(launch: offer.launch.keepingDirectories { kept.contains($0) }).line
    }

    /// The offer bar's dismiss: the offer goes, and is not offered at the next launch.
    func dismissResumeOffer(tabID id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }), tab.resumeOffer != nil else {
            return
        }
        tab.resumeOffer = nil
        persistTabs()
    }

    /// Whether Resume AI Session… is enabled: the acting tab's shell runs (`actingTab`: the terminal focused last, in
    /// the panel or the editor area) and no agent runs or starts there.
    var canResumeAISession: Bool {
        guard let tab = actingTab else {
            return false
        }
        return tab.isRunning && agentKind(ofTab: tab.id) == nil && !tab.isAwaitingAgent
    }

    /// Resume AI Session…: the agent's session picker in the acting tab, for the agent its offer names, else the
    /// last-used agent (Custom: Claude Code, Kite's default command).
    func resumeAISession() async {
        guard canResumeAISession, let tab = actingTab else {
            return
        }
        let lastUsed = AIAgentSelection(store: aiSession.settings).sparkleAgent
        let kind = tab.resumeOffer?.kind ?? Self.agentKind(for: lastUsed)
        await typeResumeLine(AgentResumeLine.picker(for: kind.toolKind), in: tab)
    }

    /// One probe round's agent in `tab` (`+Claude`): a new kind replaces what was known (its id comes with the facts),
    /// the same kind keeps its id, none clears it; an agent seen ends the offer. Returns whether the record changed.
    func noteRunningAgent(_ kind: TerminalAgentKind?, in tab: TerminalTab) -> Bool {
        var next: TerminalAgentResume?
        if let kind {
            next = kind == tab.runningAgent?.kind ? tab.runningAgent : TerminalAgentResume(kind: kind)
            if next != tab.runningAgent {
                tab.launchOptionsProcess = nil // Another agent: its own arguments are read (`+AgentFacts`).
                tab.launchArguments = nil
            }
        }
        var changed = false
        if next != tab.runningAgent {
            tab.runningAgent = next
            changed = true
        }
        if kind != nil, tab.resumeOffer != nil {
            tab.resumeOffer = nil
            changed = true
        }
        return changed
    }

    /// The facts' session id for `tab`'s running agent (`+AgentFacts`); written with the record when it changed. A
    /// round without an id keeps the known one.
    func noteAgentSessionID(_ sessionID: String?, in tab: TerminalTab) {
        guard let sessionID, let running = tab.runningAgent, running.sessionID != sessionID else {
            return
        }
        tab.runningAgent = TerminalAgentResume(kind: running.kind, sessionID: sessionID, launch: running.launch)
        persistTabs()
    }

    /// Types a resume `line` in `tab` (`typeAgentLine`); the tab's offer goes once it is typed. A busy shell shows the
    /// notice only with `reportsBusy` (the update resume tries again instead, `+UpdateResume`). An invalid line shows
    /// its notice and counts as not found: nothing to try again.
    @discardableResult
    func typeResumeLine(_ line: String, in tab: TerminalTab, reportsBusy: Bool = true) async -> AgentLineOutcome {
        let command: AISessionCommand
        do throws(AISessionCommandError) {
            command = try AISessionCommand(settingsValue: line)
        } catch {
            showAISessionNotice(.invalidCommand(error))
            return .toolNotFound
        }
        let outcome = await typeAgentLine(command, in: tab, takesBaseline: true)
        switch outcome {
        case .typed:
            if tab.resumeOffer != nil {
                tab.resumeOffer = nil
                persistTabs()
            }
        case .busy:
            if reportsBusy, !tab.isAwaitingAgent {
                showAISessionNotice(.shellBusy) // Something else runs there; a resume on its way says nothing.
            }
        case .toolNotFound, .unavailable:
            break // Not found: `typeAgentLine` showed the notice. Unavailable: the tab or its shell is gone.
        }
        return outcome
    }

    // MARK: Private

    private static func agentKind(for choice: AIAgentChoice) -> TerminalAgentKind {
        switch choice {
        case .codex: .codex
        case .claudeCode, .custom: .claude
        }
    }
}
