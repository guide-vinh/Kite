import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// TE-PTY-01 / TE-PTY-04: close-on-exec master, working directory, only fds 0/1/2, and no inherited signal state.
struct PTYSpawnHygieneTests {
    @Test func masterIsCloseOnExecAndATerminal() throws {
        let master = try PTYMasterDevice()
        defer { master.close() }
        #expect(fcntl(master.descriptor, F_GETFD) & FD_CLOEXEC != 0)
        #expect(isatty(master.descriptor) == 1)
        #expect(!master.slavePath.isEmpty)
    }

    @Test func childStartsInRequestedDirectory() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let expected = try await TerminalTestSupport.physicalPath(of: environment.directory)
        try await PTYTestChild.run(environment.shellCommand("pwd -P")) { child in
            let status = try await child.waitForExit()
            #expect(WaitStatus.decode(status) == .exited(0))
            _ = try await child.waitForOutput(expected)
            #expect(Self.lines(of: child.output) == [expected])
        }
    }

    /// A descriptor the test process leaves inheritable (a `dup` has no `FD_CLOEXEC`) must still not reach the child.
    /// The child's descriptors are read from the parent with libproc, so no listing program adds its own.
    ///
    /// Right after `execve` the new program's loader (dyld) briefly opens descriptors of its own (3–6: `/`, the OS
    /// cryptex, `dyld`, the executable) and closes them again within about a millisecond (T2 Fix round 3). So the
    /// test polls until the set is exactly 0/1/2; a descriptor leaked from Kite never closes and still fails here,
    /// reported with the last set seen.
    @Test func childHasOnlyStandardDescriptors() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let inheritable = dup(STDERR_FILENO)
        try #require(inheritable >= 0)
        defer { close(inheritable) }
        #expect(fcntl(inheritable, F_GETFD) & FD_CLOEXEC == 0)
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        let standard: [Int32] = [STDIN_FILENO, STDOUT_FILENO, STDERR_FILENO]
        try await PTYTestChild.run(request) { child in
            var lastSeen: [Int32]?
            let settled = try await child.waitUntil {
                lastSeen = Self.openDescriptors(of: child.pid)
                return lastSeen == standard
            }
            #expect(settled, "child descriptors never became \(standard); last seen: \(String(describing: lastSeen))")
        }
    }

    /// The child's open descriptors, sorted, via `proc_pidinfo(PROC_PIDLISTFDS)`.
    private static func openDescriptors(of pid: pid_t) -> [Int32]? {
        let byteCount = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard byteCount > 0 else {
            return nil
        }
        let capacity = Int(byteCount) / MemoryLayout<proc_fdinfo>.stride
        var entries = [proc_fdinfo](repeating: proc_fdinfo(), count: capacity)
        let filled = entries.withUnsafeMutableBytes { buffer in
            proc_pidinfo(pid, PROC_PIDLISTFDS, 0, buffer.baseAddress, Int32(buffer.count))
        }
        guard filled > 0 else {
            return nil
        }
        return entries.prefix(Int(filled) / MemoryLayout<proc_fdinfo>.stride).map(\.proc_fd).sorted()
    }

    private static func lines(of output: String) -> [String] {
        output.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
