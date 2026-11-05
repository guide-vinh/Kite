import Darwin
import os
@testable import TerminalKit
import Testing

/// Tells whether specific descriptors of this process have been closed, without being fooled by parallel tests.
///
/// A kqueue event registered on a descriptor is deleted by the kernel when that descriptor is closed, and a later
/// descriptor with the same number (another test's) has no event in this queue. So "the event is gone" means exactly
/// "this descriptor was closed" (the technique of `PTYSpawnErrorTests`). Counting all of the process's descriptors
/// would be flaky: the other suites open and close PTYs in parallel.
final class PTYDescriptorWatch: Sendable {
    private let queue: Int32
    private let watched = OSAllocatedUnfairLock<[(descriptor: Int32, filter: Int16)]>(initialState: [])

    init() throws {
        queue = kqueue()
        try #require(queue >= 0)
    }

    deinit {
        close(queue)
    }

    /// Starts watching `descriptor` (a disabled read or write event, so it never fires).
    func watch(_ descriptor: Int32, filter: Int16 = Int16(EVFILT_READ)) throws {
        try #require(change(descriptor, filter: filter, flags: UInt16(EV_ADD | EV_DISABLE)) == 0)
        watched.withLock { $0.append((descriptor, filter)) }
    }

    var watchedCount: Int {
        watched.withLock { $0.count }
    }

    /// Watches the master, the writer's duplicate and both ends of the reader's wake pipe of `terminal`.
    func watchAll(of terminal: PseudoTerminal) throws {
        try watch(terminal.master.descriptor)
        try watch(terminal.writer.descriptor)
        try watch(terminal.reader.wakeReadEnd)
        try watch(terminal.reader.wakeWriteDescriptor, filter: Int16(EVFILT_WRITE))
    }

    /// The watched descriptors that are still open. Checking re-adds the event of an open descriptor.
    func openDescriptors() -> [Int32] {
        watched.withLock { $0 }.compactMap { entry in
            guard change(entry.descriptor, filter: entry.filter, flags: UInt16(EV_DELETE)) == 0 else {
                return nil
            }
            _ = change(entry.descriptor, filter: entry.filter, flags: UInt16(EV_ADD | EV_DISABLE))
            return entry.descriptor
        }
    }

    /// Applies `flags` with `EV_RECEIPT`; returns 0 on success, else the error number (e.g. `ENOENT`).
    private func change(_ descriptor: Int32, filter: Int16, flags: UInt16) -> Int {
        var change = kevent(
            ident: UInt(descriptor), filter: filter, flags: flags | UInt16(EV_RECEIPT),
            fflags: 0, data: 0, udata: nil
        )
        var receipt = kevent()
        guard kevent(queue, &change, 1, &receipt, 1, nil) == 1 else {
            return Int(errno)
        }
        return receipt.flags & UInt16(EV_ERROR) != 0 ? receipt.data : 0
    }
}
