import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Spawn failures are typed `PTYError`s and leak neither the master nor a child.
struct PTYSpawnErrorTests {
    @Test func missingExecutableThrowsENOENTAndClosesMaster() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let missing = environment.directory.appending(path: "missing-\(UUID().uuidString)")
        let request = environment.request(missing, arguments: ["missing"])
        let master = try PTYMasterDevice()
        // A kqueue event registered on the master is deleted by the kernel when that descriptor is closed, and a
        // later descriptor with the same number (another parallel test's) has no event in this queue. So the event
        // still being there means exactly "this master was not closed". Comparing `fstat` identities is not enough:
        // the failed child made the slave its controlling terminal and exited as session leader, which revokes the
        // slave and frees the PTY, so another test can get the same PTY on the same number (T2 Fix round 3).
        let queue = kqueue()
        try #require(queue >= 0)
        defer { close(queue) }
        try #require(Self.changeReadEvent(of: master.descriptor, in: queue, flags: UInt16(EV_ADD | EV_DISABLE)) == 0)

        #expect(throws: PTYError.callFailed(call: "execve", code: ENOENT)) {
            _ = try PTYSpawner().launch(request, windowSize: PTYTestEnvironment.windowSize, master: master)
        }
        #expect(master.isClosed)
        #expect(Self.changeReadEvent(of: master.descriptor, in: queue, flags: UInt16(EV_DELETE)) == ENOENT)
    }

    @Test func missingWorkingDirectoryThrowsChdirENOENT() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        var request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "100"])
        request.workingDirectory = environment.directory.appending(path: "missing-\(UUID().uuidString)")
        let master = try PTYMasterDevice()
        #expect(throws: PTYError.callFailed(call: "chdir", code: ENOENT)) {
            _ = try PTYSpawner().launch(request, windowSize: PTYTestEnvironment.windowSize, master: master)
        }
        #expect(master.isClosed)
    }

    @Test func embeddedNULIsRejectedBeforeSpawning() async throws {
        let environment = try await PTYTestEnvironment()
        defer { environment.removeDirectory() }
        let request = try environment.request(environment.executable("sleep"), arguments: ["sleep", "1\u{0}00"])
        let master = try PTYMasterDevice()
        #expect(throws: PTYError.embeddedNUL) {
            _ = try PTYSpawner().launch(request, windowSize: PTYTestEnvironment.windowSize, master: master)
        }
        #expect(master.isClosed)
    }

    @Test func errorDescriptionNamesCallAndSystemMessage() {
        let description = PTYError.callFailed(call: "execve", code: ENOENT).errorDescription
        #expect(description == "execve: \(String(cString: strerror(ENOENT)))")
    }

    /// Applies `flags` to the `EVFILT_READ` event of `descriptor` in `queue` with `EV_RECEIPT`; returns the
    /// per-event result (0 on success, else the error number, e.g. `ENOENT` when no such event exists).
    private static func changeReadEvent(of descriptor: Int32, in queue: Int32, flags: UInt16) -> Int {
        var change = kevent(
            ident: UInt(descriptor), filter: Int16(EVFILT_READ), flags: flags | UInt16(EV_RECEIPT),
            fflags: 0, data: 0, udata: nil
        )
        var receipt = kevent()
        guard kevent(queue, &change, 1, &receipt, 1, nil) == 1 else {
            return Int(errno)
        }
        return receipt.flags & UInt16(EV_ERROR) != 0 ? receipt.data : 0
    }
}
