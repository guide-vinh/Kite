import CoreKit
import Foundation

/// Each agent tab's facts from the AI tool's own files (step 52, FR-TERM-89), read in the probe round that detects the
/// agents (`WorkspaceRegistry.terminalActivities(for:)`, right after `noteForegroundActivity`), and only while the
/// feed is wanted (the menu bar is shown). Per agent tab: the session names the agent process
/// (`AgentProcessReporting`, pid and start time), the feed's reader reads its facts off the main actor, and the tab
/// keeps them (`TerminalTab.agentFacts`, written only on a change). The process start also becomes the tab's
/// `agentSeenSince`, so each row's time is its own and not the first round's.
///
/// While the facts are not wanted, an agent tab whose running agent has no session id yet gets that id alone
/// (G4, `AgentSessionFactsReading.sessionID`: the pid file or the rollout's first line), in the same round, until it is
/// known; nothing is read for a tab without an agent or whose id is known.
///
/// G6: each read also feeds the tab's context series (`TerminalTab.noteContextSample`, keyed by the terminal session
/// and the agent process, on the hooks' clock); the series is forgotten when the tab has no agent.
extension TerminalTabsViewModel {
    func refreshAgentFacts(using feed: TerminalAgentFactsFeed?) async {
        guard let feed, feed.isWanted() else {
            for tab in tabs {
                tab.noteAgentFacts(nil)
                if agentKind(ofTab: tab.id) == nil {
                    tab.forgetContextSamples() // G6: kept while unread, so a reopened board goes on with the series.
                }
            }
            if let feed {
                await refreshResumeIDs(using: feed)
            }
            return
        }
        for tab in tabs {
            if agentKind(ofTab: tab.id) == nil {
                tab.noteAgentFacts(nil)
                tab.forgetContextSamples()
            } else {
                await refreshAgentFacts(of: tab, feed: feed)
            }
        }
    }

    private func refreshAgentFacts(of tab: TerminalTab, feed: TerminalAgentFactsFeed) async {
        guard let session = tab.session, let reporter = session as? any AgentProcessReporting else {
            tab.noteAgentFacts(nil)
            tab.forgetContextSamples()
            return
        }
        let sessionID = session.id
        guard let process = await reporter.agentProcess() else {
            tab.noteAgentFacts(nil)
            tab.forgetContextSamples()
            return
        }
        let folder = await folder(of: tab, session: session)
        let facts = await feed.reader.facts(for: process, workingDirectory: folder)
        guard tab.session?.id == sessionID, agentKind(ofTab: tab.id) != nil else {
            return // The tab restarted, or its agent ended, while the files were read.
        }
        let now = agentHooks.clock()
        tab.agentSeenSince = min(
            now,
            MenuBarMoment(instant: now, date: feed.wallClock()).instant(of: process.startedAt)
        )
        tab.noteAgentFacts(facts)
        tab.noteContextSample(
            facts?.context, key: AgentContextSeriesKey(terminalSessionID: sessionID, process: process), now: now
        )
        noteAgentSessionID(facts?.sessionID, in: tab) // G4: the id the next launch's Resume types (`+Resume`).
        await refreshLaunchOptions(of: tab, process: process, folder: folder, feed: feed)
    }

    /// G4: the session id of each agent tab that has none yet, read alone; RCRESUME: in the same read, that process's
    /// launch options. Nothing is read for a tab whose id is known (Remote Control turned on later is read at quit,
    /// `captureAgentLaunchOptions(using:)`).
    private func refreshResumeIDs(using feed: TerminalAgentFactsFeed) async {
        for tab in tabs where agentKind(ofTab: tab.id) != nil && tab.runningAgent?.sessionID == nil {
            guard let session = tab.session, let reporter = session as? any AgentProcessReporting,
                  let process = await reporter.agentProcess()
            else {
                continue
            }
            let sessionID = session.id
            let folder = await folder(of: tab, session: session)
            let id = await feed.reader.sessionID(for: process, workingDirectory: folder)
            guard tab.session?.id == sessionID, agentKind(ofTab: tab.id) != nil else {
                continue // The tab restarted, or its agent ended, while the file was read.
            }
            noteAgentSessionID(id, in: tab)
            await refreshLaunchOptions(of: tab, process: process, folder: folder, feed: feed)
        }
    }

    /// RCRESUME2 (FR-TERM-108): right before the app quits (⌘Q or an update relaunch), each Claude tab's launch options
    /// and its pid file's Remote Control are read once more and written with the record, so Remote Control turned on
    /// inside a session comes back on resume. Not read every round: the menu bar may be off (G4).
    func captureAgentLaunchOptions(using feed: TerminalAgentFactsFeed?) async {
        guard let feed else {
            return
        }
        for tab in tabs where tab.runningAgent?.kind == .claude {
            guard let session = tab.session, let reporter = session as? any AgentProcessReporting,
                  let process = await reporter.agentProcess()
            else {
                continue
            }
            await refreshLaunchOptions(of: tab, process: process, folder: folder(of: tab, session: session), feed: feed)
        }
    }

    /// RCRESUME (FR-TERM-108): reads `process`'s `--remote-control` and `--add-dir` once per process; RCRESUME2: reads
    /// what its pid file says about Remote Control on each call (it can be turned on inside the session) and adds
    /// it. Kept with the tab's running agent, written with the record when they changed.
    private func refreshLaunchOptions(
        of tab: TerminalTab, process: AgentProcessIdentity, folder: URL, feed: TerminalAgentFactsFeed
    ) async {
        guard let sessionID = tab.session?.id else {
            return
        }
        let isNewProcess = tab.launchOptionsProcess != process
        let arguments = isNewProcess
            ? await feed.launchOptions.launchOptions(of: process, workingDirectory: folder) : tab.launchArguments
        let session = await feed.launchOptions.sessionRemoteControl(of: process)
        guard tab.session?.id == sessionID, agentKind(ofTab: tab.id) != nil, let running = tab.runningAgent else {
            return // The tab restarted, or its agent ended, while the process was read.
        }
        tab.launchOptionsProcess = process
        tab.launchArguments = arguments
        // Unread arguments (`nil`): what is known stays, and only the pid file can add Remote Control to it.
        let options = (arguments ?? running.launch).adding(session)
        if options != running.launch {
            tab.runningAgent = running.with(launch: options)
            persistTabs()
        }
    }

    func folder(of tab: TerminalTab, session: any TerminalSession) async -> URL {
        await session.shellWorkingDirectory() ?? tab.lastKnownFolder ?? tab.workingDirectory ?? projectRoot
    }
}
