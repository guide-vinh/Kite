@testable import ClaudeStatusLine
import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// The user's status line looks and behaves the same with Kite's recorder in front: the same command run by the same
/// shell with and without it gives the same bytes on both outputs and the same exit status.
struct StatusLinePassThroughTests {
    /// `SCRIPT` stands for a script whose path has spaces and quotes.
    private static let commands = [
        "cat", // The input itself.
        "shasum", "env | sort", "pwd", "echo \"$0 $# $-\"", "umask; ulimit -n",
        "printf 'one\\ntwo\\n\\nfour'",
        "printf '\\033[32mgreen\\033[0m \\033]8;;https://example.com\\007link\\033]8;;\\007'",
        "printf '\\377\\000\\376'", // Not UTF-8.
        "sleep 0.3; echo slow", "echo shown; echo problem >&2; exit 3", "true", "exit 1", "kill -TERM $$",
        "/nowhere/status-line.sh", "echo 'it'\"'\"'s' \"quo\\\"ted\" `echo sub` $((1 + 2)) $HOME \\\\ !",
        "SCRIPT one 'two three'", "echo first\necho second\n", "echo no input read", "if true; then echo broken",
        "cat <<END\nhere\nEND",
    ]

    @Test(arguments: commands)
    func theSameBytesWithAndWithoutTheRecorder(template: String) async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let script = sandbox.root.url.appending(path: "bob's \"own\" bin/status line.sh")
        try sandbox.write(text: "#!/bin/sh\necho \"$0\" \"$#\" \"$2\"; cat\n", to: script)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let command = template.replacingOccurrences(of: "SCRIPT", with: StatusLineCommandText.quoted(script.path))
        try sandbox.write(command, to: sandbox.userSettings)
        let input = try sandbox.input()

        let plain = try await sandbox.run(command, input: input)
        let recorded = try await sandbox.run(sandbox.recording(command), input: input)

        #expect(recorded == plain)
        #expect(UsageRecordFolder(url: sandbox.records).records().count == 1, "and the usage was recorded")
    }

    @Test func aVariableOfTheTextEncodingStaysAsItWas() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("env | sort", to: sandbox.userSettings)
        let set = ["__CF_USER_TEXT_ENCODING": "0x1F5:0x1:0x2"]
        let input = try sandbox.input()
        let plain = try await sandbox.run("env | sort", input: input, environment: set)
        let recorded = try await sandbox.run(sandbox.recording("env | sort"), input: input, environment: set)
        #expect(recorded == plain)
    }

    @Test func aBigInputArrivesWhole() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("sleep 0.2; shasum", to: sandbox.userSettings)
        let input = try sandbox.input(padding: 1_000_000)
        let plain = try await sandbox.run("shasum", input: input)
        #expect(try await sandbox.run(sandbox.recording("sleep 0.2; shasum"), input: input) == plain)
    }

    /// Claude Code cancels a running status line when the next update comes: the signal must reach the user's command,
    /// not a process in front of it.
    @Test(arguments: [false, true])
    func aCancelReachesTheUsersCommand(recorded: Bool) async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let pidFile = sandbox.root.url.appending(path: "pid")
        let command = "echo $$ > '\(pidFile.path)'; exec sleep 60"
        try sandbox.write(command, to: sandbox.userSettings)
        let process = Process()
        process.executableURL = sandbox.shell
        process.arguments = ["-c", recorded ? sandbox.recording(command) : command]
        process.environment = sandbox.environment
        process.currentDirectoryURL = sandbox.project
        let pipe = Pipe()
        process.standardInput = pipe
        try process.run()
        try pipe.fileHandleForWriting.write(contentsOf: sandbox.input())
        try pipe.fileHandleForWriting.close()
        while process.isRunning, ShellScriptHarness.readPID(in: pidFile) == nil {
            try await Task.sleep(for: ShellScriptHarness.pollInterval)
        }
        #expect(ShellScriptHarness.readPID(in: pidFile) == process.processIdentifier)
        process.terminate()
    }

    @Test func withNoStatusLineNothingIsPrintedAndTheUsageIsRecorded() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let result = try await sandbox.run(sandbox.recording(nil), input: sandbox.input())
        #expect(result == ProcessResult(status: .exited(0), standardOutput: Data(), standardError: Data()))
        #expect(UsageRecordFolder(url: sandbox.records).records().count == 1)
    }

    // MARK: What can go wrong on Kite's side

    @Test(arguments: ["", "echo mine; exit 4"])
    func withoutTheRecorderTheUsersCommandStillRuns(command: String) async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        let gone = sandbox.root.url.appending(path: "Moved Kite.app/Contents/Helpers/kite-statusline")
        let input = try sandbox.input()
        let plain = try await sandbox.run(command, input: input)
        let text = sandbox.recording(command.isEmpty ? nil : command, recorder: gone)
        #expect(try await sandbox.run(text, input: input) == plain)
    }

    @Test func aRecordsFolderThatIsGoneOrReadOnlyChangesNothing() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("cat; exit 2", to: sandbox.userSettings)
        let input = try sandbox.input()
        let plain = try await sandbox.run("cat; exit 2", input: input)
        let gone = sandbox.root.url.appending(path: "gone")
        #expect(try await sandbox.run(sandbox.recording("cat; exit 2", records: gone), input: input) == plain)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: sandbox.records.path)
        #expect(try await sandbox.run(sandbox.recording("cat; exit 2"), input: input) == plain)
        #expect(UsageRecordFolder(url: sandbox.records).records().isEmpty)
    }

    @Test(arguments: ["", "not JSON", "{\"rate_limits\":\"new form\"}", "{\"rate_limits\":{\"five_hour\":[]}}", "[]"])
    func anInputKiteCannotReadStillReachesTheUsersCommand(input: String) async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        try sandbox.write("cat; echo end", to: sandbox.userSettings)
        #expect(try await sandbox.text(sandbox.recording("cat; echo end"), input: Data(input.utf8)) == input + "end\n")
        #expect(UsageRecordFolder(url: sandbox.records).records().isEmpty)
    }

    /// Only the two windows' numbers reach the disk, nothing else of the input.
    @Test func onlyPercentagesResetTimesAndTheTimeSeenAreStored() async throws {
        let sandbox = try StatusLineSandbox()
        defer { sandbox.root.remove() }
        _ = try await sandbox.run(sandbox.recording(nil), input: sandbox.input())
        let file = try #require(FileManager.default.contentsOfDirectory(
            at: sandbox.records, includingPropertiesForKeys: nil
        ).first)
        let stored = try #require(
            JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: [String: Double]]
        )
        #expect(Set(stored.keys) == ["fiveHour", "sevenDay"])
        #expect(stored.values.allSatisfy { Set($0.keys) == ["usedPercent", "resetsAt", "seenAt"] })
        #expect(stored["fiveHour"]?["usedPercent"] == 23.5)
        #expect(stored["sevenDay"]?["resetsAt"] == StatusLineSandbox.weekReset)
    }

    @Test func theDecodersDeclareNothingElse() {
        func keys<Key: CodingKey & CaseIterable>(_: Key.Type) -> Set<String> {
            Set(Key.allCases.map(\.stringValue))
        }
        #expect(keys(StatusLineInput.CodingKeys.self) == ["rate_limits", "workspace"])
        #expect(keys(StatusLineInput.Workspace.CodingKeys.self) == ["project_dir"])
        #expect(keys(StatusLineInput.RateLimits.CodingKeys.self) == ["five_hour", "seven_day"])
        #expect(keys(StatusLineLimit.CodingKeys.self) == ["used_percentage", "resets_at"])
        #expect(keys(StatusLineSettings.CodingKeys.self) == ["statusLine"])
        #expect(keys(UsageRecord.Window.CodingKeys.self) == ["usedPercent", "resetsAt", "seenAt"])
    }
}
