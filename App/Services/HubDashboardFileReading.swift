import Foundation

/// Reads the Coordinator dashboard's files (HUBV2): the hub's `projects.md` and `ledger.md`, and each listed project's
/// `docs/slp/STATUS.md`. Read only, local only, capped in size; never transcripts or terminal output.
protocol HubDashboardFileReading: Sendable {
    /// Everything in one pass, off the main actor; a file that cannot be read carries its reason.
    func read(hub: URL) async -> HubDashboardSources
    /// The folders whose changes make the files read again: the hub, and each listed project's `docs/slp/` that
    /// exists.
    func watchRoots(for sources: HubDashboardSources) async -> [URL]
}
