import Foundation

/// Builds the clean environment the login shell starts from: only `LoginShellBaseEnvironmentKey.all`.
enum LoginShellBaseEnvironment {
    private typealias Key = LoginShellBaseEnvironmentKey

    /// - Parameters:
    ///   - inherited: Kite's own process environment; only `__CF_USER_TEXT_ENCODING` is read from it.
    ///   - shell: the shell that will run (`SHELL`); `nil` omits `SHELL`.
    ///   - values: account, temp dir, default PATH and locale sources.
    /// - Returns: the allowlisted variables whose value could be derived; never an empty value.
    static func make(
        inherited: [String: String],
        shell: URL?,
        values: LoginShellSystemValues
    ) -> [String: String] {
        let user = values.accountUserName()
        let candidates: [String: String?] = [
            Key.home: values.accountHome(),
            Key.user: user,
            Key.logName: user,
            Key.shell: shell?.path,
            Key.temporaryDirectory: values.temporaryDirectory(),
            Key.lang: POSIXLocaleName.make(for: values.locale()),
            Key.path: values.defaultSearchPath(),
            Key.textEncoding: inherited[Key.textEncoding],
        ]
        return candidates.compactMapValues { value in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
    }
}
