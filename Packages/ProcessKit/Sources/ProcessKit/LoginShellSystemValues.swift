import CoreKit
import Darwin
import Foundation

/// Where the clean base environment's values come from. Injected so tests can use fake values;
/// `live()` reads the real account record, `confstr`, `FileManager` and `Locale`.
public struct LoginShellSystemValues: Sendable {
    /// The account's home directory, or `nil`.
    public let accountHome: @Sendable () -> String?
    /// The account's user name, or `nil`.
    public let accountUserName: @Sendable () -> String?
    /// The per-user temporary directory, or `nil`.
    public let temporaryDirectory: @Sendable () -> String?
    /// The system default search path, or `nil`.
    public let defaultSearchPath: @Sendable () -> String?
    /// The locale `LANG` is derived from.
    public let locale: @Sendable () -> Locale
    /// Whether macOS has the POSIX locale `LANG` would name.
    public let localeAvailability: POSIXLocaleAvailability

    public init(
        accountHome: @escaping @Sendable () -> String?,
        accountUserName: @escaping @Sendable () -> String?,
        temporaryDirectory: @escaping @Sendable () -> String?,
        defaultSearchPath: @escaping @Sendable () -> String?,
        locale: @escaping @Sendable () -> Locale,
        localeAvailability: POSIXLocaleAvailability
    ) {
        self.accountHome = accountHome
        self.accountUserName = accountUserName
        self.temporaryDirectory = temporaryDirectory
        self.defaultSearchPath = defaultSearchPath
        self.locale = locale
        self.localeAvailability = localeAvailability
    }

    /// The real values; each closure reads the system when called. Not cached.
    public static func live() -> Self {
        Self(
            accountHome: { PasswordEntryReader.currentUser { PasswordEntryReader.string($0.pw_dir) } },
            accountUserName: { PasswordEntryReader.currentUser { PasswordEntryReader.string($0.pw_name) } },
            temporaryDirectory: {
                SystemConfigurationString.value(for: _CS_DARWIN_USER_TEMP_DIR)
                    ?? FileManager.default.temporaryDirectory.path
            },
            defaultSearchPath: { SystemConfigurationString.value(for: _CS_PATH) },
            locale: { Locale.current },
            localeAvailability: .live()
        )
    }
}
