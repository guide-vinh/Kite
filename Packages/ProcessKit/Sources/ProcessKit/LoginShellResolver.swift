import Darwin
import Foundation

/// Finds the user's login shell: `$SHELL` first, then the account's shell from the user database.
public struct LoginShellResolver: Sendable {
    /// Used when `sysconf(_SC_GETPW_R_SIZE_MAX)` gives no hint.
    private static let fallbackPasswordBufferSize = 4096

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
        let suggested = sysconf(Int32(_SC_GETPW_R_SIZE_MAX))
        let size = suggested > 0 ? suggested : fallbackPasswordBufferSize
        var buffer = [CChar](repeating: 0, count: size)
        var entry = passwd()
        var result: UnsafeMutablePointer<passwd>?
        return buffer.withUnsafeMutableBufferPointer { storage -> String? in
            guard getpwuid_r(getuid(), &entry, storage.baseAddress, storage.count, &result) == 0,
                  result != nil, let shell = entry.pw_shell
            else { return nil }
            return String(cString: shell)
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
