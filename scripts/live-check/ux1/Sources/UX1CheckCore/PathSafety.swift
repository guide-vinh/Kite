import Foundation

/// Where the tool may write and delete. R1 learned that fixtures under ~/Documents trigger a privacy prompt and hang
/// the run, so the work folder (copy and fixtures) must be under /private/tmp; deletion is allowed only there.
public enum PathSafety {
    public static let workRoot = "/private/tmp"
    public static let workPrefix = "kite-ux1-live-"

    /// The run's work folder: /private/tmp/kite-ux1-live-<timestamp>.
    public static func workFolder(timestamp: String) -> String {
        "\(workRoot)/\(workPrefix)\(timestamp)"
    }

    /// True only for the run's own work folder or something inside it.
    public static func mayDelete(_ path: String) -> Bool {
        let standard = URL(fileURLWithPath: path).standardizedFileURL.path
        let parts = standard.split(separator: "/").map(String.init)
        guard parts.count >= 3, parts[0] == "private", parts[1] == "tmp" else { return false }
        return parts[2].hasPrefix(workPrefix) && parts[2].count > workPrefix.count
    }

    /// The copy's own per-app data, deleted after a session (never the user's `com.kite.app`).
    public static func copyDataPaths(home: String, bundleID: String) -> [String] {
        guard bundleID != BundleRename.userBundleID, bundleID == BundleRename.copyBundleID else { return [] }
        return [
            "\(home)/Library/Saved Application State/\(bundleID).savedState",
            "\(home)/Library/Application Support/\(bundleID)",
        ]
    }

    /// Run folder names: sortable local time, e.g. 20261115-142530.
    public static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }
}
