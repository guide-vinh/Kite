import CoreKit
import Foundation
import Observation

/// Running a task (step 47, FR-RUN-06): a new terminal tab in the task's folder, named after the task, types the task's
/// line at its first prompt; Run Again types it in the run tab while its shell is idle, else opens a new tab.
extension RunPanelViewModel {
    /// The folder `task` runs in.
    func folder(of task: ProjectTask) -> URL {
        task.folder.isEmpty ? projectRoot : projectRoot.appending(path: task.folder, directoryHint: .isDirectory)
    }

    /// The row's Run button, a double click, Return: a new run tab. While git runs the card stays and the run waits
    /// for it, as ⌘T does (UX1-18).
    func run(_ task: ProjectTask) {
        guard terminal.makeRoomForUserTab() else {
            terminal.deferUserTab { [weak self] in self?.run(task) }
            return
        }
        let folder = folder(of: task)
        guard terminal.openTab(workingDirectory: folder, startupCommand: task.commandLine),
              let tab = terminal.selectedTab
        else {
            return // The environment is still loading (the Run buttons are disabled then) or the window closed.
        }
        tab.rename(to: task.name)
        terminal.tabsDidChange()
        showTerminal(tab.id)
        begin(task, in: tab, folder: folder)
    }

    /// The Problems header's Run Again: the run tab types the line again while its shell is idle; a busy, closed or
    /// ended tab gets a new tab. Returns once the line was typed or the tab opened (tests await it).
    func runAgain() async {
        guard let previous = latestRun else { return }
        let task = previous.task
        guard let tab = liveTab(id: previous.tabID), let session = tab.session,
              await session.foregroundActivity() == .idle,
              liveTab(id: previous.tabID) === tab, tab.session === session
        else {
            run(task)
            return
        }
        terminal.select(id: tab.id)
        showTerminal(tab.id)
        begin(task, in: tab, folder: previous.folder) // Tracked before the line is typed: nothing runs before it.
        session.typeLine(task.commandLine)
    }

    /// Whether the latest run is still running in an open tab: the Problems header offers Stop instead of Run Again.
    var canStop: Bool {
        guard let run = latestRun, run.state.isRunning else { return false }
        return liveTab(id: run.tabID)?.session != nil
    }

    /// The Problems header's Stop (AUDIT3 RN6): Control-C in the run's tab, as typed there, so the task's program gets
    /// SIGINT and the run ends with its exit status. The tab stays open.
    func stop() {
        guard canStop, let run = latestRun, let session = liveTab(id: run.tabID)?.session else { return }
        session.press(.interrupt)
    }

    /// A new latest run of `task` in `tab`: the Problems list is cleared and follows this run from now on.
    func begin(_ task: ProjectTask, in tab: TerminalTab, folder: URL) {
        var record = RunRecord(task: task, tabID: tab.id, folder: folder)
        guard let session = tab.session else {
            record.state = .endedWithoutResult // The shell did not start; the tab shows why.
            latestRun = record
            return
        }
        record.needsShellIntegration = Self.lacksIntegration(session.shellIntegrationStatus)
        latestRun = record
        if case .problem = selection {
            selection = nil // The previous run's rows are gone.
        }
        let runID = record.id
        let tracker = RunTaskTracker(session: session, line: task.commandLine, tabID: tab.id) { [weak self] end in
            self?.runEnded(runID, end)
        }
        tracker.onStatusChange = { [weak self] status in
            self?.integrationChanged(runID, status)
        }
        trackers[runID] = tracker
        tracker.start()
        watchRunTabs()
        startIntegrationGrace(runID, session: session)
    }

    /// The tab of `id` while it is still open.
    func liveTab(id: UUID) -> TerminalTab? {
        terminal.tabs.first { $0.id == id }
    }

    // MARK: Private

    private func runEnded(_ runID: UUID, _ end: RunTaskEnd) {
        trackers[runID] = nil
        guard var record = latestRun, record.id == runID, record.state.isRunning else {
            return // An older run, or one whose output was read already: the list follows the latest run.
        }
        switch end {
        case .endedWithoutResult:
            record.state = .endedWithoutResult
            latestRun = record
        case let .finished(exitStatus):
            record.state = RunState(exitStatus: exitStatus)
            latestRun = record
            let output = liveTab(id: record.tabID)?.session?.lastCommandOutput() ?? ""
            parse(output, for: runID)
        }
    }

    private func integrationChanged(_ runID: UUID, _ status: ShellIntegrationStatus) {
        guard var record = latestRun, record.id == runID, record.state.isRunning else { return }
        let lacks = Self.lacksIntegration(status)
        if record.needsShellIntegration != lacks {
            record.needsShellIntegration = lacks
            latestRun = record
        }
    }

    /// A shell still `.waiting` after the grace has no working integration: Problems offers Read Output.
    private func startIntegrationGrace(_ runID: UUID, session: any TerminalSession) {
        guard session.shellIntegrationStatus == .waiting else { return }
        let grace = integrationGrace
        Task { [weak self, weak session] in
            // A cancelled sleep only ends the wait early; the status read after it decides.
            try? await Task.sleep(for: grace)
            guard let self, let session, session.shellIntegrationStatus == .waiting,
                  var record = latestRun, record.id == runID, record.state.isRunning
            else { return }
            record.needsShellIntegration = true
            latestRun = record
        }
    }

    /// Ends the latest run without a result once its tab is closed (a closed tab's session may never report its exit).
    private func watchRunTabs() {
        guard !isWatchingTabs else { return }
        isWatchingTabs = true
        withObservationTracking {
            _ = terminal.tabs
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.runTabsChanged()
            }
        }
    }

    private func runTabsChanged() {
        isWatchingTabs = false
        let openIDs = Set(terminal.tabs.map(\.id))
        for (runID, tracker) in trackers where !openIDs.contains(tracker.tabID) {
            trackers[runID] = nil
            tracker.tabClosed()
        }
        if !trackers.isEmpty {
            watchRunTabs()
        }
    }

    /// Whether `status` means no command ends will come (off, failed to install, another shell).
    static func lacksIntegration(_ status: ShellIntegrationStatus) -> Bool {
        switch status {
        case .active, .waiting: false
        case .off, .unavailable, .unsupportedShell: true
        }
    }
}
