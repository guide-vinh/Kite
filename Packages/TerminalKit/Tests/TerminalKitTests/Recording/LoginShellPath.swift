import Darwin
import Foundation
@testable import TerminalKit

/// The recording machine's login-shell PATH, resolved at runtime (Supervisor decision 2026-11-20, brief KX-01): the
/// user's login shell (`$SHELL`, else the account's shell from `getpwuid`) runs as a login, interactive shell on its
/// own PTY with the test process's environment and prints `$PATH` between two `separator` bytes, so nvm, Homebrew
/// and similar setups are found without naming any directory. Used only to find a program to record (htop, fzf);
/// the recorded child still gets the system default path, and the resolved PATH is never written anywhere.
enum LoginShellPath {
    /// The byte printed before and after `$PATH` (ASCII record separator: never part of a PATH or a prompt).
    static let separator: UInt8 = 0x1E
    /// The shell command: `printf '\036%s\036' "$PATH"`.
    private static let command = "printf '\\036%s\\036' \"$PATH\""
    private static let shellVariable = "SHELL"

    /// The login-shell PATH, or `nil` when no shell is found, it does not finish in time or prints no PATH.
    static func value() async -> String? {
        guard let shell = loginShell() else {
            return nil
        }
        let request = PTYSpawnRequest(
            executable: shell,
            arguments: [shell.lastPathComponent, "-l", "-i", "-c", command],
            environment: ProcessInfo.processInfo.environment,
            workingDirectory: FileManager.default.temporaryDirectory
        )
        guard let session = try? RecordingPTYSession(request, size: RecordingLimits.defaultSize) else {
            return nil // The shell could not be spawned: no login-shell PATH, the caller reports "not installed".
        }
        // A shell that does not exit in time (an rc file waiting for input) gives no PATH; it is killed below.
        let exited = await (try? session.waitForExit(timeout: RecordingTiming.loginShellTimeout)) != nil
        await session.terminate()
        return exited ? path(in: session.output) : nil
    }

    /// The executable called `name` in the first login-shell PATH directory that has it.
    static func executable(named name: String) async -> URL? {
        guard let value = await value() else {
            return nil
        }
        return SystemPath.executable(named: name, onPath: value)
    }

    static func hasExecutable(named name: String) async -> Bool {
        await executable(named: name) != nil
    }

    /// The text between the first two `separator` bytes of `output` (whatever rc files print around it is
    /// ignored); `nil` without two separators or with nothing between them.
    static func path(in output: [UInt8]) -> String? {
        let parts = output.split(separator: separator, omittingEmptySubsequences: false)
        guard parts.count >= 3, !parts[1].isEmpty else {
            return nil
        }
        return String(decoding: parts[1], as: UTF8.self)
    }

    /// `$SHELL` when it names an executable, else the account's login shell.
    private static func loginShell() -> URL? {
        let candidates = [ProcessInfo.processInfo.environment[shellVariable], accountShell()]
        return candidates.compactMap(\.self)
            .filter { !$0.isEmpty && FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(filePath: $0, directoryHint: .notDirectory) }
            .first
    }

    private static func accountShell() -> String? {
        guard let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell else {
            return nil
        }
        return String(cString: shell)
    }
}
