import Foundation
import LiveCheckCore

/// The git part of the fixtures. Git runs with no global or system config, no prompts, `LC_ALL=C`, and a local
/// author, so nothing depends on the user's git setup.
struct GitFixtures: Sendable {
    let tools: ToolBox
    let fixtures: URL

    static let environment = [
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_TERMINAL_PROMPT": "0",
        "LC_ALL": "C",
    ]

    /// `origin.git` (bare), `in-sync` (one commit, pushed, tracking), `ahead` (one more local commit).
    func makeRepos() async throws {
        let origin = fixtures.appendingPathComponent(FixtureContents.originRepo)
        let inSync = fixtures.appendingPathComponent(FixtureContents.inSyncRepo)
        let ahead = fixtures.appendingPathComponent(FixtureContents.aheadRepo)
        try await git(["init", "-q", "--bare", "-b", FixtureContents.branch, origin.path])
        try await git(["clone", "-q", origin.path, inSync.path])
        try await configureAuthor(inSync)
        try write(FixtureContents.notesText, to: inSync.appendingPathComponent(FixtureContents.notesFile))
        try await git(["-C", inSync.path, "add", FixtureContents.notesFile])
        try await git(["-C", inSync.path, "commit", "-q", "-m", FixtureContents.notesCommit])
        try await git(["-C", inSync.path, "push", "-q", "-u", "origin", FixtureContents.branch])
        try await git(["clone", "-q", origin.path, ahead.path])
        try await configureAuthor(ahead)
        let notes = ahead.appendingPathComponent(FixtureContents.notesFile)
        try write(FixtureContents.notesText + FixtureContents.aheadAppend, to: notes)
        try await git(["-C", ahead.path, "commit", "-q", "-am", FixtureContents.aheadCommit])
    }

    /// `projects/p1`…`p8`: one commit each, no remote.
    func makeProjects() async throws {
        let folder = fixtures.appendingPathComponent(FixtureContents.projectsFolder)
        for name in FixtureContents.projectNames {
            let repo = folder.appendingPathComponent(name)
            try await git(["init", "-q", "-b", FixtureContents.branch, repo.path])
            try await configureAuthor(repo)
            try write(FixtureContents.projectReadme(name), to: repo.appendingPathComponent(FixtureContents.notesFile))
            try await git(["-C", repo.path, "add", FixtureContents.notesFile])
            try await git(["-C", repo.path, "commit", "-q", "-m", FixtureContents.projectCommit(name)])
        }
    }

    /// An empty repository at `folder` (no commit): makes the folder a working tree's root, so a file in it opened from
    /// the system opens this folder as its project, never a repository around the agent folder (ADR
    /// 2026-12-04-document-types).
    func initRepository(at folder: URL) async throws {
        try await git(["init", "-q", "-b", FixtureContents.branch, folder.path])
    }

    /// `git status -sb` of a fixture repo (for the dry-run output).
    func shortStatus(_ name: String) async throws -> String {
        let repo = fixtures.appendingPathComponent(name)
        return try await git(["-C", repo.path, "status", "-sb"]).output
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func configureAuthor(_ repo: URL) async throws {
        try await git(["-C", repo.path, "config", "user.name", FixtureContents.authorName])
        try await git(["-C", repo.path, "config", "user.email", FixtureContents.authorEmail])
    }

    @discardableResult
    private func git(_ arguments: [String]) async throws -> ShellResult {
        try await tools.shell.checked(tools.tool("git"), arguments, extraEnvironment: Self.environment)
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: url)
    }
}
