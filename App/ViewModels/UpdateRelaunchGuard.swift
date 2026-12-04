import Foundation
import os

/// UPDATEWAIT: an update relaunch never silently stops a running terminal command. When the updater is about to quit
/// Kite into an installed update (`UpdateChecking.shouldPostponeRelaunch`), the relaunch is held and the terminals are
/// probed (`busyTabs`: a foreground job that is not an agent idle at its prompt,
/// `TerminalTabsViewModel.blocksUpdate`). None busy: the relaunch goes on at once (today's flow). Otherwise one
/// question names them (`ask`) and the choice decides:
/// - Update When They Finish (default): probed again every `Timing.updateWaitPollInterval`; the relaunch goes on once
///   none is busy.
/// - Update Now: the relaunch goes on now (the commands stop).
/// - Later: the relaunch stays held; the update installs when Kite quits, without relaunching (Sparkle).
@MainActor
final class UpdateRelaunchGuard {
    /// Waits `duration`; returns `false` when the wait was cancelled.
    typealias Sleeper = @MainActor (Duration) async -> Bool

    private let busyTabs: @MainActor () async -> [TerminalBusyTab]
    private let ask: @MainActor ([TerminalBusyTab]) async -> UpdateWaitChoice
    private let pollInterval: Duration
    private let sleep: Sleeper
    private let logger: Logger
    /// The held relaunch being decided (tests await it); a new request replaces it.
    private(set) var pending: Task<Void, Never>?

    init(
        busyTabs: @escaping @MainActor () async -> [TerminalBusyTab],
        ask: @escaping @MainActor ([TerminalBusyTab]) async -> UpdateWaitChoice,
        pollInterval: Duration = Timing.updateWaitPollInterval,
        sleep: @escaping Sleeper = UpdateRelaunchGuard.taskSleep,
        logger: Logger
    ) {
        self.busyTabs = busyTabs
        self.ask = ask
        self.pollInterval = pollInterval
        self.sleep = sleep
        self.logger = logger
    }

    /// The real wait.
    static let taskSleep: Sleeper = { duration in
        do {
            try await Task.sleep(for: duration)
            return true
        } catch {
            return false // Cancelled: a newer relaunch request took over.
        }
    }

    /// The updater's question: always holds the relaunch, and calls `install` once the terminals allow it (at once
    /// when none runs a command).
    func shouldPostponeRelaunch(install: @escaping @MainActor () -> Void) -> Bool {
        pending?.cancel()
        pending = Task { [weak self] in
            await self?.decide(install: install)
        }
        return true
    }

    // MARK: Private

    private func decide(install: @escaping @MainActor () -> Void) async {
        let busy = await busyTabs()
        guard !busy.isEmpty, !Task.isCancelled else {
            if !Task.isCancelled {
                install()
            }
            return
        }
        logger.info("Update relaunch held: \(busy.count, privacy: .public) terminals run commands")
        switch await ask(busy) {
        case .now:
            logger.info("Update relaunch: now")
            install()
        case .later:
            logger.info("Update relaunch: later (installs on quit)")
        case .whenTheyFinish:
            guard await waitUntilIdle() else {
                return
            }
            logger.info("Update relaunch: the commands finished")
            install()
        }
    }

    /// Probes every `pollInterval` until no terminal is busy; `false` when cancelled.
    private func waitUntilIdle() async -> Bool {
        while true {
            guard await sleep(pollInterval), !Task.isCancelled else {
                return false
            }
            if await busyTabs().isEmpty {
                return true
            }
        }
    }
}
