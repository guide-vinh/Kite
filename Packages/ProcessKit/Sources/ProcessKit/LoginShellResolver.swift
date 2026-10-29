import Darwin
import Foundation

/// Finds the user's login shell: `$SHELL` first, then the account's shell from the user database.
public struct LoginShellResolver: Sendable {
    private let environment: [String: String]
    private let accountShellPath: @Sendable () -> String?

    /// - Parameters:
    ///   - environment: the app's environment (composition root passes `ProcessInfo.processInfo.environment`).
    ///   - accountShellPath: usually `LoginShellResolver.accountShellPath`; injected for tests.
    public init(environment: [String: String], accountShellPath: @escaping @Sendable () -> String?) {
        self.environment = environment
        self.accountShellPath = accountShellPath
    }

    /// The current user's shell from `getpwuid_r(getuid())`, or `nil`. Pure read, no state.
    public static func accountShellPath() -> String? {
        PasswordEntryReader.currentUser { entry in
            entry.pw_shell.map { String(cString: $0) }
        }
    }

    /// The first candidate that is an absolute path to an executable, non-directory file.
    public func resolve() -> URL? {
        let candidates = [environment["SHELL"], accountShellPath()]
        for case let path? in candidates where Self.isUsableShell(path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }

    private static func isUsableShell(_ path: String) -> Bool {
        !path.isEmpty && (path as NSString).isAbsolutePath && ExecutableFileCheck.isExecutableFile(atPath: path)
    }
}
