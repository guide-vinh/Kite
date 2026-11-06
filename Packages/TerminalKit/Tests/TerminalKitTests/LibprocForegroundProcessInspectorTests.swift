import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// The inspector on descriptors that are not a terminal, and the naming of a process group.
struct LibprocForegroundProcessInspectorTests {
    /// Whether the pipe behind `writeEnd` has lost its read end. Asked of the pipe, not of the read end's number: tests
    /// run in parallel in one process, and another test can get that number the moment it is closed.
    private static func readEndIsClosed(writeEnd: Int32) -> Bool {
        var byte: UInt8 = 0
        return write(writeEnd, &byte, 1) == -1 && errno == EPIPE
    }

    @Test func pipeIsIdleAndTheDescriptorIsClosed() async throws {
        var ends: [Int32] = [-1, -1]
        try #require(pipe(&ends) == 0)
        defer { close(ends[1]) }
        try #require(fcntl(ends[1], F_SETNOSIGPIPE, 1) == 0) // The write below reports EPIPE; no signal ends the tests.
        let readEnd = ends[0]

        let activity = await LibprocForegroundProcessInspector().activity(
            shellPID: getpid(),
            terminalDescriptor: readEnd
        )
        #expect(activity == .idle)
        #expect(Self.readEndIsClosed(writeEnd: ends[1]), "the inspector owns the descriptor and must close it")
    }

    @Test func invalidDescriptorIsIdle() async {
        let activity = await LibprocForegroundProcessInspector().activity(shellPID: getpid(), terminalDescriptor: -1)
        #expect(activity == .idle)
    }

    @Test func ownProcessGroupIsNamedUniquely() {
        let names = LibprocForegroundProcessInspector.processes(inGroup: getpgrp()).names
        #expect(!names.isEmpty)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { !$0.isEmpty && !$0.contains("/") })
    }

    /// SEC-11 (brief T18 fix round 1): names reach the quit dialog without controls or bidi controls, capped.
    @Test(arguments: [
        ("a\u{202E}gnp", "agnp"),
        ("tool\u{1B}[2J\u{07}", "tool[2J"),
        ("x\u{85}y\u{7F}\u{2066}z", "xyz"),
        ("Tiếng Việt", "Tiếng Việt"),
    ])
    func displayNameHasNoControls(name: String, shown: String) {
        #expect(LibprocForegroundProcessInspector.displayName(name) == shown)
    }

    @Test func displayNameIsCappedInCharacters() {
        let limit = ForegroundProcessLimits.maxDisplayNameLength
        #expect(LibprocForegroundProcessInspector.displayName(String(repeating: "é", count: limit)).count == limit)
        #expect(LibprocForegroundProcessInspector.displayName(String(repeating: "é", count: limit + 1)).count == limit)
    }

    @Test func missingProcessGroupHasNoNames() {
        // Process groups are named after a process id; pid_t's maximum is never in use.
        let processes = LibprocForegroundProcessInspector.processes(inGroup: pid_t.max)
        #expect(processes.names.isEmpty)
        #expect(!processes.includesClaude)
    }
}
