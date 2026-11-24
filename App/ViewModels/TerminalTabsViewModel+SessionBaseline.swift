import CoreKit
import Foundation

/// Session baselines (G2, FR-GIT-21): a snapshot of a tab's working tree when its AI session starts, kept on the tab
/// in memory only. New AI Session and the coordinator (`+AISession`) start it as the tab opens, and the typed command
/// waits for it up to `baselineHooks.holdLimit`; a tab where Kite first sees an agent the user started by hand
/// (`+Claude`) gets one then. Both late cases are marked "taken after the start". The snapshot runs off the main
/// thread (`GitSnapshotting` is a `Sendable` service).
extension TerminalTabsViewModel {
    /// Starts the snapshot of `tab`'s start folder; `nil` when no baseline can be taken (no snapshot service) or the
    /// tab already has one (or one is under way).
    @discardableResult
    func startSessionBaseline(for tab: TerminalTab, afterStart: Bool) -> AISessionBaselineHold? {
        guard let resolve = baselineHooks.snapshotter, tab.sessionBaseline == nil else {
            return nil
        }
        let hold = AISessionBaselineHold(isAfterStart: afterStart)
        let folder = tab.workingDirectory ?? projectRoot
        let startedAt = agentHooks.clock()
        tab.sessionBaseline = .pending
        Task { [weak self, weak tab] in
            let result = await Self.snapshot(of: folder, using: resolve)
            defer { hold.landed() }
            guard let self, let tab, !hold.isDropped else {
                return
            }
            switch result {
            case nil:
                tab.sessionBaseline = nil
            case let .success(snapshot)?:
                tab.sessionBaseline = .ready(AISessionBaseline(
                    tree: snapshot.tree, skippedLargeFiles: snapshot.skippedLargeFiles, folder: folder,
                    takenAfterStart: hold.landsAfterStart, startedAt: startedAt, takenAt: agentHooks.clock()
                ))
            case let .failure(error)?:
                logger.info("No session baseline: \(String(describing: error), privacy: .private)")
                tab.sessionBaseline = .failed(AISessionBaselineFailure(error))
            }
        }
        return hold
    }

    /// Waits for `hold`'s snapshot up to the hold limit, then marks the command as typed from now on.
    func waitForSessionBaseline(_ hold: AISessionBaselineHold?) async {
        guard let hold else {
            return
        }
        await hold.wait(limit: baselineHooks.holdLimit)
        hold.markReleased()
    }

    /// The session did not start (the tool was not found): no baseline, also when the snapshot lands later.
    func dropSessionBaseline(of tab: TerminalTab, hold: AISessionBaselineHold?) {
        guard let hold else {
            return
        }
        hold.drop()
        tab.sessionBaseline = nil
    }

    /// `nil`: no snapshot service yet (git is not available); the tab then has no baseline.
    private static func snapshot(
        of folder: URL,
        using resolve: @MainActor () async -> (any GitSnapshotting)?
    ) async -> Result<GitSnapshot, GitError>? {
        guard let service = await resolve() else {
            return nil
        }
        do throws(GitError) {
            return try await .success(service.snapshot(of: folder))
        } catch {
            return .failure(error)
        }
    }
}
