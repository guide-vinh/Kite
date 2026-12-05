import Foundation

/// AR.sparkle (SPARKLEINSTALL): the hook commands of a real Sparkle install in the copy (the app's `LiveCheckHook`
/// `checkForUpdates` and `windowButton`).
public extension CopyHook {
    /// Check for Updates… of the copy's real updater (its local feed).
    static func checkForUpdatesCommand(id: String, pid: Int32) -> [String: Any] {
        [Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "checkForUpdates", Field.characters: ""]
    }

    /// Clicks the button titled `title` in any visible window of the copy, sheets first (Sparkle's update windows).
    static func windowButtonCommand(_ title: String, id: String, pid: Int32) -> [String: Any] {
        [Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "windowButton", Field.characters: title]
    }
}
