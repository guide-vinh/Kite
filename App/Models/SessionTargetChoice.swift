import Foundation

/// Which AI session "This session" shows (FR-GIT-23, FR-GIT-25), pure. The selected terminal tab when it has a
/// baseline in the panel's repository, else the tab whose baseline is newest. Without one, the reason: a failed
/// baseline's (the last tab's), else "not a repository" when the panel says so, else one still being taken, else no AI
/// session.
///
/// "Selected", not "focused": a click into the Changes panel takes the keyboard from the terminal, and the session
/// shown must not change with it.
enum SessionTargetChoice {
    /// One terminal tab as the choice sees it.
    struct Tab: Equatable {
        let id: UUID
        let name: String
        let baseline: AISessionBaselineState?
    }

    static func target(tabs: [Tab], selectedTabID: UUID?, repositoryRoot: URL?) -> SessionChangesTarget? {
        guard let repositoryRoot else {
            return nil
        }
        let candidates = tabs.compactMap { tab -> (id: UUID, baseline: AISessionBaseline)? in
            guard let baseline = tab.baseline?.baseline, contains(repositoryRoot, baseline.folder) else { return nil }
            return (tab.id, baseline)
        }
        let newest = candidates.max { $0.baseline.takenAt < $1.baseline.takenAt }
        let chosen = candidates.first { $0.id == selectedTabID } ?? newest
        return chosen.map { SessionChangesTarget(tabID: $0.id, baseline: $0.baseline, repositoryRoot: repositoryRoot) }
    }

    static func unavailableReason(tabs: [Tab], isRepository: Bool) -> SessionChangesUnavailableReason {
        let states = tabs.compactMap(\.baseline)
        if let failure = states.reversed().lazy.compactMap(failure(of:)).first {
            return SessionChangesUnavailableReason(failure)
        }
        if !isRepository {
            return .notARepository
        }
        return states.contains(.pending) ? .pending : .noAISession
    }

    /// The names of the other tabs whose live baseline is in the same repository: their agents edit the same tree.
    static func otherSessions(tabs: [Tab], target: SessionChangesTarget) -> [String] {
        tabs.filter { tab in
            guard tab.id != target.tabID, let baseline = tab.baseline?.baseline else { return false }
            return contains(target.repositoryRoot, baseline.folder)
        }
        .map(\.name)
    }

    /// Whether `folder` is `root` or inside it, symbolic links resolved (git reports the resolved root).
    static func contains(_ root: URL, _ folder: URL) -> Bool {
        let rootComponents = root.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        let folderComponents = folder.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        return folderComponents.starts(with: rootComponents)
    }

    private static func failure(of state: AISessionBaselineState) -> AISessionBaselineFailure? {
        if case let .failed(failure) = state {
            return failure
        }
        return nil
    }
}
