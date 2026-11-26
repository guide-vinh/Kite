import Foundation

/// Appearance of one launch of the copy. The copy's own setting decides it: before every launch the app's
/// `appearance.mode` (`AppSettings.appearance`, applied at launch by `AppKitAppearanceApplier` as `NSApp.appearance`)
/// is written into the copy's domain as the app stores it (JSON of `AppearancePreference`'s raw value) and read back
/// (`CopyAppearanceSeeder`). LC2 run 2 (K): the `-AppleInterfaceStyle Dark` launch argument alone reaches the
/// process's defaults but AppKit does not take the system appearance from it on this macOS (a probe app reads "Dark"
/// from its defaults and still has an Aqua effective appearance), so the dark launch was light. The argument is still
/// passed; the system setting is never changed.
public enum Appearance: String, Sendable, CaseIterable {
    case light
    case dark

    /// The settings key (`AppSettings.appearance`).
    public static let key = "appearance.mode"

    public var launchArguments: [String] {
        switch self {
        case .light: []
        case .dark: ["-AppleInterfaceStyle", "Dark"]
        }
    }

    /// The JSON text the app stores (`JSONEncoder` of `AppearancePreference.light` / `.dark`).
    public var storedJSON: String {
        "\"\(rawValue)\""
    }

    /// The write into the copy's domain.
    public var defaultsEntry: DefaultsEntry {
        DefaultsEntry(key: Self.key, value: .data(Data(storedJSON.utf8)))
    }

    /// The copy's exported settings store exactly this appearance.
    public func isStored(in prefs: TerminalPrefs) -> Bool {
        prefs.string(Self.key) == rawValue
    }
}
