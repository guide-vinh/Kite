@testable import ClaudeStatusLine
import CoreKit
import Foundation
import os
@testable import ProcessKit
import Testing

/// The `--settings` file of a session Kite starts, against a stub `claude` and real shells with a fixture home; and
/// every case in which Kite starts Claude Code exactly as before.
struct ClaudeStatusLineLauncherTests {
    private struct Setup {
        let sandbox: StatusLineSandbox
        let folder: URL
        let environment: ShellEnvironment

        /// - Parameters:
        ///   - version: what the stub prints for `--version`; `nil`: no `claude` on the path.
        ///   - zshrc: the fixture home's `.zshrc`.
        init(version: String? = "2.1.332 (Claude Code)", zshrc: String = "") throws {
            sandbox = try StatusLineSandbox()
            folder = sandbox.root.url.appending(path: "App Support")
            let bin = try sandbox.root.makeDirectory("bin")
            if let version {
                let claude = bin.appending(path: "claude")
                try sandbox.write(
                    text: "#!/bin/sh\n[ \"$*\" = --version ] || exit 9\necho '\(version)'\n", to: claude
                )
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: claude.path)
            }
            try sandbox.write(text: zshrc, to: sandbox.home.appending(path: ".zshrc"))
            // The stub's folder and the system's only, never the developer's PATH: without a stub, a `claude` found
            // there would be the real CLI, and the version check would run it.
            let path = "\(bin.path):/usr/bin:/bin"
            let variables = ["HOME": sandbox.home.path, "ZDOTDIR": sandbox.home.path, "PATH": path]
            let lookup = ShellEnvironment(shell: nil, variables: variables, source: .loginShell)
            let found = PathExecutableLocator().locate("claude", in: lookup)
            try #require(found == nil || found?.path.hasPrefix(bin.path) == true, "only the stub is on the path")
            let zsh = try #require(PathExecutableLocator().locate("zsh", in: lookup))
            environment = ShellEnvironment(shell: zsh, variables: variables, source: .loginShell)
        }

        func launcher(recorder: URL? = nil, isWanted: Bool = true) -> ClaudeStatusLineLauncher {
            ClaudeStatusLineLauncher(
                folder: folder, recorder: recorder ?? sandbox.recorder, runner: sandbox.runner,
                locator: PathExecutableLocator(), homeDirectory: sandbox.home,
                logger: Logger(subsystem: "ProcessKitTests", category: "StatusLine")
            ) { isWanted }
        }

        func file(recorder: URL? = nil, isWanted: Bool = true) async -> URL? {
            await launcher(recorder: recorder, isWanted: isWanted)
                .settingsFile(folder: sandbox.project, in: environment)
        }
    }

    private func statusLine(in file: URL) throws -> [String: Any] {
        let object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(Array(object.keys) == ["statusLine"], "nothing else is overridden")
        return try #require(object["statusLine"] as? [String: Any])
    }

    @Test func theUsersFieldsAreKeptAndTheCommandRecords() async throws {
        let setup = try Setup()
        defer { setup.sandbox.root.remove() }
        let fields: [String: Any] = [
            "padding": 2,
            "refreshInterval": 5,
            "hideVimModeIndicator": true,
            "later": [1.5, "x"],
        ]
        try setup.sandbox.write("cat | shasum", to: setup.sandbox.userSettings, fields: fields)
        let before = try Data(contentsOf: setup.sandbox.userSettings)
        let file = try #require(await setup.file())
        var written = try statusLine(in: file)
        let command = try #require(written.removeValue(forKey: "command") as? String)
        #expect(written as NSDictionary == fields.merging(["type": "command"]) { $1 } as NSDictionary)
        let input = try setup.sandbox.input()
        #expect(try await setup.sandbox.run(command, input: input)
            == setup.sandbox.run("cat | shasum", input: input))
        let records = ClaudeStatusLineLauncher.recordsFolder(in: setup.folder)
        #expect(UsageRecordFolder(url: records).records().count == 1)
        #expect(try Data(contentsOf: setup.sandbox.userSettings) == before)
        #expect(
            try FileManager.default.contentsOfDirectory(atPath: setup.sandbox.home.path + "/.claude")
                == ["settings.json"],
            "nothing is written under the config folder"
        )
    }

    @Test func withNoStatusLineOnlyTheRecorderIsSet() async throws {
        let setup = try Setup()
        defer { setup.sandbox.root.remove() }
        let written = try await statusLine(in: #require(setup.file()))
        #expect(Set(written.keys) == ["type", "command"])
    }

    @Test func theSameStatusLineGivesTheSameFileAndAnotherAppPathAnother() async throws {
        let setup = try Setup()
        defer { setup.sandbox.root.remove() }
        let first = try #require(await setup.file())
        #expect(await setup.file() == first)
        let moved = setup.sandbox.root.url.appending(path: "Kite 2.app/kite-statusline")
        try FileManager.default.createDirectory(
            at: moved.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(at: setup.sandbox.recorder, to: moved)
        let second = try #require(await setup.file(recorder: moved))
        #expect(second != first)
        #expect(FileManager.default.fileExists(atPath: first.path), "a running session's file stays")
    }

    @Test(arguments: [
        "",
        "alias claude='claude --verbose'\n",
        "claude() { command claude --verbose \"$@\" }\n",
        "echo hi\n",
    ])
    func anAliasWithoutSettingsIsFine(zshrc: String) async throws {
        let setup = try Setup(zshrc: zshrc)
        defer { setup.sandbox.root.remove() }
        #expect(await setup.file() != nil)
    }

    // MARK: As without Kite

    @Test(arguments: [
        "alias claude='claude --settings ~/mine.json'\n", "alias claude='claude --setting-sources user'\n",
        "claude() { command claude --settings=x \"$@\" }\n", "alias claude=~/.claude/local/claude\n",
    ])
    func anAliasWithItsOwnSettingsIsLeftAlone(zshrc: String) async throws {
        let setup = try Setup(zshrc: zshrc)
        defer { setup.sandbox.root.remove() }
        #expect(await setup.file() == nil)
    }

    @Test(arguments: [nil, "1.0.40 (Claude Code)", "2.1.210 (Claude Code)", "unknown", ""])
    func anOldOrUnknownClaudeIsLeftAlone(version: String?) async throws {
        let setup = try Setup(version: version)
        defer { setup.sandbox.root.remove() }
        #expect(await setup.file() == nil)
        #expect(!FileManager.default.fileExists(atPath: setup.folder.path))
    }

    @Test func unreadableSettingsAMissingRecorderAndAHiddenIconAreLeftAlone() async throws {
        let setup = try Setup()
        defer { setup.sandbox.root.remove() }
        #expect(await setup.file(isWanted: false) == nil)
        #expect(await setup.file(recorder: setup.sandbox.root.url.appending(path: "gone")) == nil)
        try setup.sandbox.write(text: "{ broken", to: setup.sandbox.userSettings)
        #expect(await setup.file() == nil)
    }

    @Test func versionsCompareByNumber() throws {
        #expect(try #require(ClaudeCodeVersion(output: "2.1.211")) >= .minimum)
        #expect(try #require(ClaudeCodeVersion(output: "2.10.0 (Claude Code)\n")) >= .minimum)
        #expect(try #require(ClaudeCodeVersion(output: "2.1.99")) < .minimum)
        #expect(ClaudeCodeVersion(output: "v2") == nil)
    }
}
