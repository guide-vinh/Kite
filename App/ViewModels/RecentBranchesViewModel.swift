import CoreKit
import Foundation
import Observation
import os

/// The Welcome recents rows' branch lines (round 3 item 5): read once per Welcome appearance through the CoreKit
/// `GitService` (`status(at:)`), one folder after another, never on every render. The service comes from `makeService`,
/// which the composition root builds once the login-shell environment is ready (git runs with it, CLAUDE.md §4), so
/// the first read waits for that; the reads themselves are async process runs, off the main thread.
@MainActor
@Observable
final class RecentBranchesViewModel {
    /// The line per recent folder; a folder without one (not a repository, failed read) is absent.
    private(set) var branches: [URL: RecentBranch] = [:]

    @ObservationIgnored private let makeService: @MainActor () async -> (any GitService)?
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var service: (any GitService)?
    /// Bumped by every `load`; an older load drops its results.
    @ObservationIgnored private var generation = 0

    /// - Parameter makeService: the status service, or `nil` when none can be made (no lines then).
    init(makeService: @escaping @MainActor () async -> (any GitService)?, logger: Logger) {
        self.makeService = makeService
        self.logger = logger
    }

    /// The line for `url`, if any.
    func branch(for url: URL) -> RecentBranch? {
        branches[url]
    }

    /// Reads the branch of each folder in `urls` (the available recents) and publishes them together. A newer call
    /// supersedes this one: its results are dropped.
    func load(_ urls: [URL]) async {
        generation += 1
        let current = generation
        guard let service = await resolvedService() else {
            return
        }
        var loaded: [URL: RecentBranch] = [:]
        for url in urls {
            guard current == generation, !Task.isCancelled else {
                return
            }
            loaded[url] = await RecentBranch(read(url, with: service))
        }
        guard current == generation, !Task.isCancelled else {
            return
        }
        branches = loaded
    }

    private func read(_ url: URL, with service: any GitService) async -> Result<GitRepositoryStatus, GitError> {
        do {
            return try await .success(service.status(at: url))
        } catch {
            log(error)
            return .failure(error)
        }
    }

    private func resolvedService() async -> (any GitService)? {
        if let service {
            return service
        }
        service = await makeService()
        return service
    }

    /// A folder that is not a repository is expected (no line); other failures are logged, without the path.
    private func log(_ error: GitError) {
        if case .notARepository = error {
            return
        }
        logger.error("Recent project branch was not read: \(error.localizedDescription, privacy: .private)")
    }
}
