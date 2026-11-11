import Foundation

/// Combines the readings of the frontmost app (Accessibility's focused application, NSWorkspace's frontmost
/// application, the window server's front normal window owner) into the one id `FocusGuard` evaluates. Strict: when
/// the available readings disagree, the result is one that is not the copy, so a stale reading can never let an
/// event through.
public enum FrontmostResolution {
    public static func combined(accessibility: String?, workspace: String?, copyBundleID: String) -> String? {
        combined([accessibility, workspace], copyBundleID: copyBundleID)
    }

    /// The first available reading that is not the copy; else the copy when a reading says so; else `nil`.
    public static func combined(_ readings: [String?], copyBundleID: String) -> String? {
        let available = readings.compactMap(\.self)
        return available.first { $0 != copyBundleID } ?? available.first
    }
}
