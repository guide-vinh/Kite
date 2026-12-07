@testable import ClaudeStatusLine
import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// Which status line is the user's: the documented precedence, found again at each run of the recorder.
struct StatusLineSettingsTests {
    private func shown(
        _ sandbox: StatusLineSandbox,
        atLaunch: String? = nil,
        project: URL? = nil
    ) async throws -> String {
        try await sandbox.text(sandbox.recording(atLaunch), input: sandbox.input(project: project))
    }

    @Test func localWinsOverSharedOverUser() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let folder = sandbox.project.appending(path: ".claude")
        #expect(try await shown(sandbox) == "")
        try sandbox.write("echo user", to: sandbox.userSettings)
        #expect(try await shown(sandbox) == "user\n")
        try sandbox.write("echo shared", to: folder.appending(path: "settings.json"))
        #expect(try await shown(sandbox) == "shared\n")
        try sandbox.write(nil, to: folder.appending(path: "settings.local.json"))
        #expect(try await shown(sandbox) == "shared\n", "a file without the key sets nothing")
        try sandbox.write("echo local", to: folder.appending(path: "settings.local.json"))
        #expect(try await shown(sandbox) == "local\n")
    }

    @Test func theConfigFolderVariableIsFollowed() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("echo home", to: sandbox.userSettings)
        let config = sandbox.root.url.appending(path: "other config")
        try sandbox.write("echo other", to: config.appending(path: "settings.json"))
        let text = try await sandbox.text(
            sandbox.recording("echo home"), input: sandbox.input(), environment: ["CLAUDE_CONFIG_DIR": config.path]
        )
        #expect(text == "other\n")
    }

    /// `/statusline` and an edited file change a running session's line, as without Kite.
    @Test func aChangeWhileTheSessionRunsIsFollowed() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("echo edited", to: sandbox.userSettings)
        #expect(try await shown(sandbox, atLaunch: "echo launch") == "edited\n")
        try sandbox.write(nil, to: sandbox.userSettings)
        #expect(try await shown(sandbox, atLaunch: "echo launch") == "", "removed")
        try sandbox.write(text: "{\"statusLine\": {\"type\": \"comm", to: sandbox.userSettings)
        #expect(try await shown(sandbox, atLaunch: "echo launch") == "launch\n", "half written")
    }

    @Test func aWorktreesLocalFileIsTheMainCheckouts() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let main = try sandbox.root.makeDirectory("main")
        let worktree = try sandbox.root.makeDirectory("worktree")
        let gitFolder = main.appending(path: ".git/worktrees/worktree")
        try sandbox.write(text: "../..\n", to: gitFolder.appending(path: "commondir"))
        try sandbox.write(text: "gitdir: \(gitFolder.path)\n", to: worktree.appending(path: ".git"))
        try sandbox.write("echo starting folder", to: worktree.appending(path: ".claude/settings.local.json"))
        #expect(try await shown(sandbox, project: worktree) == "starting folder\n")
        try sandbox.write("echo main checkout", to: main.appending(path: ".claude/settings.local.json"))
        #expect(try await shown(sandbox, project: worktree) == "main checkout\n")
        let inside = main.appending(path: "Sources")
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        #expect(try await shown(sandbox, project: inside) == "main checkout\n", "a folder inside the repository")
    }

    @Test func aRepositoryAtTheHomeFolderKeepsTheStartingFoldersFile() throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try FileManager.default.createDirectory(
            at: sandbox.home.appending(path: ".git"), withIntermediateDirectories: true
        )
        let project = sandbox.home.appending(path: "app", directoryHint: .isDirectory)
        let files = StatusLineSettingsFiles(
            project: project, configDirectory: sandbox.home.appending(path: ".claude"), homeDirectory: sandbox.home
        )
        #expect(files.urls.map(\.lastPathComponent) == ["settings.local.json", "settings.json", "settings.json"])
        #expect(files.urls.first?.path.hasPrefix(project.path) == true)
    }

    @Test(arguments: [
        "{", "{\"statusLine\": null}", "{\"statusLine\": \"echo\"}", "{\"statusLine\": {\"command\": \"echo\"}}",
        "{\"statusLine\": {\"type\": \"other\", \"command\": \"echo\"}}", "{\"statusLine\": {\"type\": \"command\"}}",
        "{\"statusLine\": {\"type\": \"command\", \"command\": \" \"}}", "// comment\n{}",
    ])
    func aFormKiteDoesNotKnowIsUnreadable(text: String) throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write(text: text, to: sandbox.userSettings)
        let files = StatusLineSettingsFiles(
            project: sandbox.project, configDirectory: sandbox.userSettings.deletingLastPathComponent(),
            homeDirectory: sandbox.home
        )
        #expect(StatusLineResolver.resolve(files) == .unreadable)
    }
}
