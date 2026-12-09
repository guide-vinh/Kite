import CoreKit
import Foundation
import GitKit
import Observation

/// The name sheet of New AI Session in New Worktree… (G5): the branch name (prefilled with the suggestion), its live
/// validation from the pure rules (no git call per keystroke), the folder it makes, where it starts from, and Create's
/// progress and failure. A failure keeps the sheet and the name.
@MainActor
@Observable
final class WorktreeNamePromptViewModel: Identifiable {
    /// What the sheet hands back when the worktree exists.
    struct Created: Sendable, Equatable {
        var folder: URL
        var branch: String
        /// Git made the worktree but could not record its base branch (`.worktreeBaseNotRecorded`).
        var baseNotRecorded: Bool
    }

    enum State: Sendable, Equatable {
        case editing
        case creating
        /// The error (the sheet words it in its `\.locale`'s language); `detail`: git's own output when it has one.
        case failed(GitError, detail: String?)
    }

    let id = UUID()
    /// The project whose window shows the sheet (the one the command was chosen in).
    let project: URL
    let context: GitWorktreeContext
    var name: String
    private(set) var state = State.editing

    @ObservationIgnored private let issuesOf: @MainActor (String, GitWorktreeContext) -> [GitBranchNameIssue]
    @ObservationIgnored private let add: @MainActor (String) async throws(GitError) -> GitWorktree
    @ObservationIgnored private let finish: @MainActor (Created) -> Void

    /// - Parameters:
    ///   - issues: the pure validation (`GitWorktreeManaging.branchNameIssues`).
    ///   - add: adds the worktree (`GitWorktreeManaging.addWorktree(branch:in:)` for `project`).
    ///   - finish: called once the worktree exists; the owner closes the sheet and opens the project.
    init(
        project: URL,
        context: GitWorktreeContext,
        issues: @escaping @MainActor (String, GitWorktreeContext) -> [GitBranchNameIssue],
        add: @escaping @MainActor (String) async throws(GitError) -> GitWorktree,
        finish: @escaping @MainActor (Created) -> Void
    ) {
        self.project = project
        self.context = context
        name = context.suggestedBranch
        issuesOf = issues
        self.add = add
        self.finish = finish
    }

    var issues: [GitBranchNameIssue] {
        issuesOf(name, context)
    }

    /// The first issue's text, shown under the field; `nil` while the name is usable.
    var issueMessage: String? {
        issues.first?.message
    }

    /// `issueMessage` in `locale`'s language (the sheet's `\.locale`).
    func issueMessage(locale: Locale) -> String? {
        issues.first?.message(locale: locale)
    }

    var isCreating: Bool {
        state == .creating
    }

    var canCreate: Bool {
        !isCreating && issues.isEmpty
    }

    /// The folder Create makes, as the service makes it: `<container>/<slug of the name>`. `nil` while the name has an
    /// issue, so the sheet never shows a folder for a name git would refuse.
    var folder: URL? {
        guard issues.isEmpty else { return nil }
        return Self.folder(for: name, in: context)
    }

    private static func folder(for name: String, in context: GitWorktreeContext) -> URL {
        context.containerFolder.appending(path: GitBranchNameRules.slug(for: name), directoryHint: .isDirectory)
    }

    var origin: WorktreeOrigin {
        if let branch = context.currentBranch {
            return .branch(branch)
        }
        let fact = ProjectWorktreeFact(project: project, context: context)
        let head = context.worktrees.first { $0.path == fact.worktreeFolder }?.head?.hex ?? ""
        return .detached(shortID: String(head.prefix(Limits.shortObjectIDLength)))
    }

    /// Why Create failed; the sheet shows it in its `\.locale`'s language.
    var failure: GitError? {
        if case let .failed(error, _) = state {
            return error
        }
        return nil
    }

    var failureDetail: String? {
        if case let .failed(_, detail) = state {
            return detail
        }
        return nil
    }

    /// Return and Create: adds the worktree. Does nothing while the name has an issue or git already works.
    func create() async {
        guard canCreate else {
            return
        }
        let branch = name
        let folder = Self.folder(for: branch, in: context)
        state = .creating
        do throws(GitError) {
            let worktree = try await add(branch)
            finish(Created(folder: worktree.path, branch: branch, baseNotRecorded: false))
        } catch .worktreeBaseNotRecorded {
            finish(Created(folder: folder, branch: branch, baseNotRecorded: true)) // The worktree exists.
        } catch {
            state = .failed(error, detail: Self.detail(of: error))
        }
    }

    /// Typing after a failure goes back to editing (the failure text goes; the name stays).
    func nameChanged() {
        if case .failed = state {
            state = .editing
        }
    }

    private static func detail(of error: GitError) -> String? {
        switch error {
        case let .worktreeAddFailed(output) where !output.isEmpty:
            output
        default:
            nil
        }
    }
}
