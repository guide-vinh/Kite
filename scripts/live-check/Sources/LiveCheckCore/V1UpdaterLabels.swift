import Foundation

/// V1.updater: the copy's English texts for the updater, copied from the app's string catalogs (each line names its
/// key).
public enum V1UpdaterLabels {
    /// `Localizable.xcstrings` `menu.app.checkForUpdates`: the app menu item (`UpdateCommands`).
    public static let checkForUpdatesItem = "Check for Updates…"
    /// `Settings.xcstrings` `settings.general.checksForUpdates`: the General switch's title and AX label.
    public static let automaticSwitch = "Check for updates automatically"
    /// `settings.general.checksForUpdates.unavailable`: the switch's hint without an updater (the inert state).
    public static let unavailableHint = "Updates are off in this build. The setting is kept for builds that have them."
    /// Start of `settings.general.checksForUpdates.note`: the hint with a running updater (must not show).
    public static let availableHint = "Once a day, Kite reads its release feed on GitHub."

    /// The inert hint shows and the running updater's hint does not (texts of the Settings window).
    public static func showsInertHint(_ texts: [String]) -> Bool {
        texts.contains { $0.contains(unavailableHint) } && !texts.contains { $0.contains(availableHint) }
    }
}
