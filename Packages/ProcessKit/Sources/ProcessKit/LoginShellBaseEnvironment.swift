import CoreKit
import Foundation

/// Builds the clean environment the login shell starts from: only `LoginShellBaseEnvironmentKey.all`.
enum LoginShellBaseEnvironment {
    private typealias Key = LoginShellBaseEnvironmentKey

    /// - Parameters:
    ///   - inherited: Kite's own process environment; only `LoginShellBaseEnvironmentKey.inherited`
    ///     (`__CF_USER_TEXT_ENCODING`, `SSH_AUTH_SOCK`) is read from it.
    ///   - shell: the shell that will run (`SHELL`); `nil` omits `SHELL`.
    ///   - values: account, temp dir, default PATH and locale sources.
    /// - Returns: the allowlisted variables whose value could be derived; never an empty value.
    static func make(
        inherited: [String: String],
        shell: URL?,
        values: LoginShellSystemValues
    ) -> [String: String] {
        let user = values.accountUserName()
        let localeVariable = UTF8LocaleVariable.resolve(for: values.locale(), availability: values.localeAvailability)
        var candidates: [String: String?] = [
            Key.home: values.accountHome(),
            Key.user: user,
            Key.logName: user,
            Key.shell: shell?.path,
            Key.temporaryDirectory: values.temporaryDirectory(),
            localeVariable.key: localeVariable.value,
            Key.path: values.defaultSearchPath(),
        ]
        for key in Key.inherited {
            candidates[key] = inherited[key]
        }
        return candidates.compactMapValues { value in
            guard let value, !value.isEmpty else { return nil }
            return value
        }
    }

    /// The captured environment without the `LC_CTYPE` this base seeded, when the user's own startup files chose a
    /// locale (`LANG` or `LC_ALL`). Left in, it would override that choice for every program the user runs. A value
    /// the shell set differently is the user's and stays.
    static func removingUnusedLocaleSeed(from captured: [String: String], base: [String: String]) -> [String: String] {
        let seed = UTF8LocaleVariable.fallback
        guard base[seed.key] == seed.value, captured[seed.key] == seed.value,
              captured[Key.lang] != nil || captured[Key.allCategories] != nil
        else {
            return captured
        }
        return captured.filter { $0.key != seed.key }
    }
}
