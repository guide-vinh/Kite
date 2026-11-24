import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// `agentProcess` of the libproc inspector (step 52): which member of a group is the agent, its start time, and the
/// descriptor it owns.
struct LibprocAgentProcessTests {
    /// A start time read from libproc is in the past, but not before the test process started a day ago at most.
    private static let plausibleAge: TimeInterval = 24 * 60 * 60

    private static func readEndIsClosed(writeEnd: Int32) -> Bool {
        var byte: UInt8 = 0
        return write(writeEnd, &byte, 1) == -1 && errno == EPIPE
    }

    @Test func pipeHasNoAgentAndTheDescriptorIsClosed() async throws {
        var ends: [Int32] = [-1, -1]
        try #require(pipe(&ends) == 0)
        defer { close(ends[1]) }
        try #require(fcntl(ends[1], F_SETNOSIGPIPE, 1) == 0)
        let agent = await LibprocForegroundProcessInspector().agentProcess(
            shellPID: getpid(),
            terminalDescriptor: ends[0]
        )
        #expect(agent == nil)
        #expect(Self.readEndIsClosed(writeEnd: ends[1]), "the inspector owns the descriptor and must close it")
    }

    @Test func invalidDescriptorHasNoAgent() async {
        let agent = await LibprocForegroundProcessInspector().agentProcess(shellPID: getpid(), terminalDescriptor: -1)
        #expect(agent == nil)
    }

    @Test func theFirstAgentInPidOrderIsChosen() {
        let members: [(pid: pid_t, path: String)] = [
            (10, "/opt/tools/bin/node"),
            (11, "/opt/tools/lib/node_modules/@vendor/codex/vendor/arm64/codex/codex"),
            (12, "/opt/tools/bin/claude"),
        ]
        let agent = LibprocForegroundProcessInspector.firstAgent(among: members)
        #expect(agent?.pid == 11)
        #expect(agent?.kind == .codex)
    }

    @Test func claudeWinsOverCodexInOnePath() {
        let agent = LibprocForegroundProcessInspector.firstAgent(among: [(7, "/tools/codex/claude")])
        #expect(agent?.kind == .claude)
    }

    @Test func aGroupWithoutAnAgentHasNone() {
        let members: [(pid: pid_t, path: String)] = [(3, "/bin/sleep"), (4, "/tools/claudette")]
        #expect(LibprocForegroundProcessInspector.firstAgent(among: members) == nil)
        #expect(LibprocForegroundProcessInspector.agentProcess(inGroup: pid_t.max) == nil)
    }

    @Test func ownStartTimeIsInThePast() throws {
        let started = try #require(LibprocForegroundProcessInspector.startTime(of: getpid()))
        let now = Date()
        #expect(started <= now)
        #expect(now.timeIntervalSince(started) < Self.plausibleAge)
    }

    @Test func missingProcessHasNoStartTime() {
        #expect(LibprocForegroundProcessInspector.startTime(of: pid_t.max) == nil)
        #expect(LibprocForegroundProcessInspector.startTime(of: 0) == nil)
    }

    /// An inspector that only implements the original two methods gets the default: `nil`, descriptor closed.
    @Test func defaultImplementationClosesTheDescriptor() async throws {
        var ends: [Int32] = [-1, -1]
        try #require(pipe(&ends) == 0)
        defer { close(ends[1]) }
        try #require(fcntl(ends[1], F_SETNOSIGPIPE, 1) == 0)
        let agent = await MinimalInspector().agentProcess(shellPID: getpid(), terminalDescriptor: ends[0])
        #expect(agent == nil)
        #expect(Self.readEndIsClosed(writeEnd: ends[1]))
    }
}

/// Implements only the methods `ForegroundProcessInspecting` had before step 52.
private struct MinimalInspector: ForegroundProcessInspecting {
    func activity(shellPID _: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity {
        close(terminalDescriptor)
        return .idle
    }

    func workingDirectory(shellPID _: Int32) async -> URL? {
        nil
    }
}
