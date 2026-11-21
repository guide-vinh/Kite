import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// Finding and tail-reading a Claude Code transcript (step 52): the long-cwd search, the size cap on a huge file,
/// and the cache by size and modification date.
struct ClaudeTranscriptTailTests {
    /// 20 MB of filler lines, as in a long session.
    private static let hugeBytes = 20 * 1024 * 1024
    private static let fillerLine: String = {
        let output = String(repeating: "x", count: 1000)
        return #"{"type":"user","isSidechain":false,"message":{"role":"user","content":[{"type":"tool_result","#
            + #""tool_use_id":"toolu_f","content":""# + output + #""}]}}"# + "\n"
    }()

    private static func usageLine(input: Int) -> String {
        #"{"type":"assistant","isSidechain":false,"timestamp":"2026-11-20T10:00:00.000Z","message":{"#
            + #""model":"claude-opus-5-5","usage":{"input_tokens":"# + "\(input)"
            + #","cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}"# + "\n"
    }

    /// `first`, then filler up to `hugeBytes`, then `last`.
    private static func writeHuge(_ file: URL, first: String, last: String) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var data = Data(first.utf8)
        let filler = Data(fillerLine.utf8)
        data.reserveCapacity(hugeBytes + filler.count)
        while data.count < hugeBytes {
            data.append(filler)
        }
        data.append(Data(last.utf8))
        try data.write(to: file)
    }

    @Test func aLongCwdIsFoundBySearchingTheProjectFolders() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        let longCwd = "/Volumes/Work/" + String(repeating: "deeply-nested-folder/", count: 12)
        #expect(ClaudeProjectFolder.name(forWorkingDirectory: longCwd) == nil)
        try sandbox.installPid("pid-busy.json", cwd: longCwd)
        try sandbox.installTranscript("claude-working.jsonl", folder: "-Volumes-Work-deeply-nested-shortened-1x2y3z")
        let facts = await sandbox.reader().facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(facts?.currentTool == "Bash")
    }

    @Test func aTranscriptOutsideItsEncodedFolderIsSearchedFor() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        try sandbox.installTranscript("claude-working.jsonl", folder: "-Volumes-Work-renamed-app")
        let facts = await sandbox.reader().facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(facts?.model == "claude-opus-5-5")
    }

    @Test func theTailOfAHugeFileHoldsTheLastUsage() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        let file = try sandbox.installTranscript("claude-working.jsonl")
        try Self.writeHuge(file, first: Self.usageLine(input: 111), last: Self.usageLine(input: 222))
        let counting = CountingFileReader()
        let facts = await sandbox.reader(fileReader: counting)
            .facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(facts?.context?.usedTokens == 222)
        #expect(counting.tailReads == 1)
        #expect(counting.largestTail == ProcessKitLimits.agentTranscriptInitialTailBytes)
    }

    @Test func theCapHoldsWhenTheUsageIsTooFarBack() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        let file = try sandbox.installTranscript("claude-working.jsonl")
        try Self.writeHuge(file, first: Self.usageLine(input: 111), last: "")
        let counting = CountingFileReader()
        let log = RecordingFactsLog()
        let facts = await sandbox.reader(fileReader: counting, log: log)
            .facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(facts?.status == .working)
        #expect(facts?.context == nil, "the only usage is 20 MB back, past the cap")
        #expect(counting.largestTail == ProcessKitLimits.agentTranscriptMaxTailBytes)
        #expect(counting.tailReads == 5) // 256 KiB, 512 KiB, 1 MiB, 2 MiB, 4 MiB
        let reads = log.events.compactMap { event -> Int? in
            guard case let .tailRead(_, _, _, bytes) = event else {
                return nil
            }
            return bytes
        }
        #expect(reads == [ProcessKitLimits.agentTranscriptMaxTailBytes])
    }

    @Test func anUnchangedTranscriptIsNotReadAgain() async throws {
        let sandbox = try AgentSessionSandbox()
        defer { sandbox.root.remove() }
        try sandbox.installPid("pid-busy.json")
        let file = try sandbox.installTranscript("claude-working.jsonl")
        let counting = CountingFileReader()
        let reader = sandbox.reader(fileReader: counting)
        let first = await reader.facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        let second = await reader.facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(first == second)
        #expect(counting.tailReads == 1)

        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(Self.usageLine(input: 333).utf8))
        try handle.close()
        let third = await reader.facts(for: AgentSessionSandbox.claudeProcess(), workingDirectory: nil)
        #expect(third?.context?.usedTokens == 333)
        #expect(counting.tailReads == 2)
    }
}
