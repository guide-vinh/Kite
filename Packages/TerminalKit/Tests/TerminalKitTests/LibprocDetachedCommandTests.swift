import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// UPDATEWAIT: a foreground job "runs a command" when one of its members has a child in another process group (Claude
/// Code's tool commands run in their own session); helpers in the job's own group do not count.
struct LibprocDetachedCommandTests {
    private static let sleepSeconds = "30"

    @Test func aChildInTheSameGroupIsNotACommand() {
        let children: [(pid: pid_t, group: pid_t)] = [(101, 100), (102, 100)]
        #expect(!LibprocForegroundProcessInspector.hasDetachedChild(group: 100, children: children))
    }

    @Test func aChildInItsOwnGroupIsACommand() {
        let children: [(pid: pid_t, group: pid_t)] = [(101, 100), (205, 205)]
        #expect(LibprocForegroundProcessInspector.hasDetachedChild(group: 100, children: children))
    }

    @Test func noChildrenIsNoCommand() {
        #expect(!LibprocForegroundProcessInspector.hasDetachedChild(group: 100, children: []))
        #expect(!LibprocForegroundProcessInspector.runsDetachedCommand(group: pid_t.max))
    }

    @Test func invalidDescriptorRunsNoCommand() async {
        let runs = await LibprocForegroundProcessInspector().runsDetachedCommand(
            shellPID: getpid(), terminalDescriptor: -1
        )
        #expect(!runs)
    }

    /// The reader on a real process: a child started in a new session (as Claude Code starts a tool command) is found
    /// as a child of this process, in its own group.
    @Test func aNewSessionChildIsReadWithItsOwnGroup() throws {
        let child = try Self.spawnSleepInNewSession()
        defer {
            kill(child, SIGKILL)
            var status: Int32 = 0
            waitpid(child, &status, 0)
        }
        #expect(LibprocForegroundProcessInspector.childIDs(of: getpid()).contains(child))
        #expect(LibprocForegroundProcessInspector.processGroup(of: child) == child)
        #expect(LibprocForegroundProcessInspector.processGroup(of: getpid()) != child)
    }

    private static func spawnSleepInNewSession() throws -> pid_t {
        var attributes: posix_spawnattr_t?
        try #require(posix_spawnattr_init(&attributes) == 0)
        defer { posix_spawnattr_destroy(&attributes) }
        try #require(posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID)) == 0)
        let path = "/bin/sleep"
        var pid: pid_t = 0
        let arguments = [path, sleepSeconds].map { strdup($0) } + [nil]
        defer { arguments.forEach { free($0) } }
        let result = posix_spawn(&pid, path, nil, &attributes, arguments, nil)
        try #require(result == 0)
        return pid
    }
}
