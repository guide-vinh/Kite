import Foundation

/// Brief HARNESS3 item 2: every row starts without terminal tabs remembered from an earlier row. The copy restores a
/// project's tabs (`AppSettings.terminalOpenTabs`, FR-TERM-18) whenever the project opens again, so a row that opens
/// a fixture an earlier row used got that row's tabs, names and saved output. Before each row the runner deletes these
/// keys from the copy's own domain (never another domain) and reads the domain back: a key still there fails the row.
/// The setting "Restore terminal tabs" itself stays on, so rows that test restoring (V1.restore, 43.5) still work
/// within their own row.
public enum RowStartCleanup {
    /// The copy's per-project record of open terminal tabs.
    public static let keys = [T43Labels.openTabsKey]

    /// `defaults` arguments, one call per key, for `domain`; throws unless `domain` is the copy's own.
    public static func deleteArguments(domain: String, identity: CopyIdentity) throws -> [[String]] {
        try CleanupPathPolicy(identity: identity).validate(domain)
        guard identity.isCopy(bundleID: domain) else {
            throw CleanupPathError.notTheCopys(domain)
        }
        return keys.map { ["delete", domain, $0] }
    }

    /// The keys still stored after the cleanup (empty = a clean row start).
    public static func leftovers(in prefs: TerminalPrefs) -> [String] {
        keys.filter { prefs.values[$0] != nil }
    }
}
