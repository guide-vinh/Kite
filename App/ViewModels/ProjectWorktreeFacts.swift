import CoreKit
import Foundation
import Observation
import os

/// The worktree fact of every open project (G5): whether it is a linked worktree, its main worktree and branch.
/// Read when a project's workspace is made (`WorkspaceRegistry.onWorkspaceCreated`) and after Kite adds or removes a
/// worktree; never polled. The rail (G5-C) and the worktree commands read it.
@MainActor
@Observable
final class ProjectWorktreeFacts {
    /// Facts by project URL; a project not in it is still being read.
    private(set) var facts: [URL: ProjectWorktreeFact] = [:]

    /// Builds the worktree service once the login-shell environment is ready; `nil` when it cannot be built.
    @ObservationIgnored private let service: @MainActor () async -> (any GitWorktreeManaging)?
    @ObservationIgnored private let logger: Logger
    /// The latest read of each project: an older read that answers later is dropped.
    @ObservationIgnored private var reads: [URL: UUID] = [:]

    init(service: @escaping @MainActor () async -> (any GitWorktreeManaging)?, logger: Logger) {
        self.service = service
        self.logger = logger
    }

    func fact(for project: URL) -> ProjectWorktreeFact? {
        facts[project]
    }

    /// Reads the fact of `project` again (replacing the old one when the read answers).
    func refresh(_ project: URL) async {
        let read = UUID()
        reads[project] = read
        let fact = await readFact(of: project)
        guard reads[project] == read else {
            return // A newer read was started meanwhile.
        }
        reads[project] = nil
        facts[project] = fact
    }

    /// Reads the facts of `projects` one after another.
    func refresh(_ projects: [URL]) async {
        for project in projects {
            await refresh(project)
        }
    }

    /// The folder is gone (a removed worktree): the facts of every project at or inside it go, paths compared with
    /// links resolved (git's path and the project's URL may spell the folder differently).
    func forget(_ folder: URL) {
        let root = ProjectWorktreeFact.comparablePath(folder)
        let gone = Set(facts.keys).union(reads.keys).filter { url in
            let path = ProjectWorktreeFact.comparablePath(url)
            return path == root || path.hasPrefix(root + "/")
        }
        for url in gone {
            reads[url] = nil
            facts[url] = nil
        }
    }

    private func readFact(of project: URL) async -> ProjectWorktreeFact {
        guard let service = await service() else {
            logger.error("Worktree facts: no git service")
            return ProjectWorktreeFact(kind: .failed(message: GitError.gitNotFound.localizedDescription))
        }
        do throws(GitError) {
            let context = try await service.context(for: project)
            return ProjectWorktreeFact(project: project, context: context)
        } catch .notARepository {
            return .notRepository
        } catch {
            logger.error("Worktree facts could not be read")
            return ProjectWorktreeFact(kind: .failed(message: error.localizedDescription))
        }
    }
}
