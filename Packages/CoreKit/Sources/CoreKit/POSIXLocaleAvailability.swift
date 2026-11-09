import Darwin
import xlocale

/// Whether a POSIX locale name (`en_US.UTF-8`) exists on this system. Injected so tests can use a table of fakes.
public struct POSIXLocaleAvailability: Sendable {
    /// Every category a program asks for with `setlocale(LC_ALL, "")`. `LC_ALL_MASK` itself is a compound C macro
    /// Swift does not import. All of them, because `LANG` feeds all of them: `UTF-8` alone is a valid `LC_CTYPE` on
    /// macOS but not a locale `LANG` may name.
    private static let allCategories = LC_COLLATE_MASK | LC_CTYPE_MASK | LC_MESSAGES_MASK
        | LC_MONETARY_MASK | LC_NUMERIC_MASK | LC_TIME_MASK

    /// `true` when `name` can be loaded as a locale for every category.
    public let isInstalled: @Sendable (String) -> Bool

    public init(isInstalled: @escaping @Sendable (String) -> Bool) {
        self.isInstalled = isInstalled
    }

    /// The real check: `newlocale`, which unlike `setlocale` changes no process-wide state. The handle is freed at
    /// once. An empty name is refused because `newlocale` reads it as "take the locale from the environment".
    public static func live() -> Self {
        Self { name in
            guard !name.isEmpty, let handle = newlocale(allCategories, name, nil) else {
                return false
            }
            freelocale(handle)
            return true
        }
    }
}
