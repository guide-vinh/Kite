import Foundation

/// Sparkle off in the copy only (brief LC2-p5 item 1). Sparkle reads each setting from the host's preferences first
/// and falls back to Info.plist (`SUHost boolForKey:`), and Kite writes its own setting `updates.checksAutomatically`
/// (default on) into Sparkle's `SUEnableAutomaticChecks` preference before `start()` (`SparkleUpdateChecker`). So the
/// Info.plist keys alone do not stop the checks: the copy's own preferences domain (never `com.kite.app`) also gets
/// Kite's setting off and both Sparkle keys off before every launch. With `SUEnableAutomaticChecks` set, Sparkle never
/// shows its permission prompt (`startUpdateCycle`) and schedules no check (`scheduleNextUpdateCheck…`). `SUFeedURL`
/// and `SUPublicEDKey` stay, so the updater is still present.
public enum CopyUpdaterSettings {
    /// Sparkle's switch for scheduled checks (`SUEnableAutomaticChecksKey`).
    public static let automaticChecksKey = "SUEnableAutomaticChecks"
    /// Sparkle's switch for downloading and installing updates on its own (`SUAutomaticallyUpdateKey`).
    public static let automaticUpdateKey = "SUAutomaticallyUpdate"
    /// Kite's typed setting `AppSettings.checksForUpdatesAutomatically` (stored as JSON-encoded `Data`).
    public static let kiteSettingKey = "updates.checksAutomatically"
    /// The JSON text Kite stores for `false`.
    public static let kiteOffJSON = "false"

    /// Written into the copy's Info.plist before signing.
    public static let infoPlistValues: [String: Bool] = [automaticChecksKey: false, automaticUpdateKey: false]

    /// Written into the copy's preferences domain before every launch.
    public static var defaultsEntries: [DefaultsEntry] {
        [
            DefaultsEntry(key: kiteSettingKey, value: .data(Data(kiteOffJSON.utf8))),
            DefaultsEntry(key: automaticChecksKey, value: .bool(false)),
            DefaultsEntry(key: automaticUpdateKey, value: .bool(false)),
        ]
    }
}
