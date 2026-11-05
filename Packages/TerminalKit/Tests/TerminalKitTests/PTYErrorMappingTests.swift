import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// Every failure the PTY layer can produce maps to a localized `TerminalError` without paths.
struct PTYErrorMappingTests {
    private static let parentName = "parent-folder-name"
    private static let shell = FileManager.default.temporaryDirectory
        .appending(path: parentName).appending(path: "shell-name")
    private static let workingDirectory = FileManager.default.temporaryDirectory
        .appending(path: parentName).appending(path: "project-folder")

    /// Every error `PTYMasterDevice`, `PTYSpawner` (all `kite_pty_spawn` stages), `PTYTerminalSettings`,
    /// `PTYWindowSize`, `CStringArray`, `PTYWriter` and `PTYReader` can throw, with the expected mapping.
    static let cases: [(PTYError, TerminalError)] = [
        (.callFailed(call: "posix_openpt", code: EAGAIN), .terminalDeviceUnavailable),
        (.callFailed(call: "grantpt", code: EINVAL), .terminalDeviceUnavailable),
        (.callFailed(call: "unlockpt", code: EINVAL), .terminalDeviceUnavailable),
        (.callFailed(call: "ptsname_r", code: ERANGE), .terminalDeviceUnavailable),
        (.callFailed(call: "open(slave)", code: ENXIO), .terminalDeviceUnavailable),
        (.callFailed(call: "tcsetattr", code: EINVAL), .terminalDeviceUnavailable),
        (.callFailed(call: "ioctl(TIOCSWINSZ)", code: ENOTTY), .terminalDeviceUnavailable),
        (.callFailed(call: "chdir", code: ENOENT), .workingDirectoryMissing(workingDirectory)),
        (.callFailed(call: "kite_pty_spawn", code: EINVAL), .startFailed(shell: shell)),
        (.callFailed(call: "pipe", code: EMFILE), .startFailed(shell: shell)),
        (.callFailed(call: "fork", code: EAGAIN), .startFailed(shell: shell)),
        (.callFailed(call: "setsid", code: EPERM), .startFailed(shell: shell)),
        (.callFailed(call: "ioctl(TIOCSCTTY)", code: EPERM), .startFailed(shell: shell)),
        (.callFailed(call: "dup2", code: EBADF), .startFailed(shell: shell)),
        (.callFailed(call: "execve", code: ENOENT), .startFailed(shell: shell)),
        (.callFailed(call: "strdup", code: ENOMEM), .startFailed(shell: shell)),
        (.callFailed(call: "fcntl(F_DUPFD_CLOEXEC)", code: EMFILE), .startFailed(shell: shell)),
        (.callFailed(call: "fcntl(F_SETFL)", code: EINVAL), .startFailed(shell: shell)),
        (.callFailed(call: "fcntl(F_SETFD)", code: EINVAL), .startFailed(shell: shell)),
        (.embeddedNUL, .startFailed(shell: shell)),
    ]

    @Test(arguments: cases)
    func ptyErrorMappingCoversEveryCall(error: PTYError, expected: TerminalError) throws {
        let mapped = PTYErrorMapping.terminalError(
            for: error,
            shell: Self.shell,
            workingDirectory: Self.workingDirectory
        )
        #expect(mapped == expected)
        let description = try #require(mapped.errorDescription)
        #expect(!description.isEmpty)
        #expect(!description.contains("/"))
        #expect(!description.contains(Self.parentName))
    }

    @Test func everyTerminalDeviceCallIsCovered() {
        let covered = Set(Self.cases.compactMap { error, _ -> String? in
            guard case let .callFailed(call, _) = error else {
                return nil
            }
            return call
        })
        #expect(PTYErrorMapping.terminalDeviceCalls.isSubset(of: covered))
        #expect(PTYErrorMapping.workingDirectoryCalls.isSubset(of: covered))
    }
}
