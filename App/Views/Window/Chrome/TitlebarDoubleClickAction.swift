import Foundation

/// What a double click on a window's empty title band does: System Settings > Desktop & Dock > "Double-click a
/// window's title bar to" (Fill, Zoom, Minimize, Do Nothing). Kite only reads the system's value, at each click; it
/// never writes it and adds no setting of its own (TITLEZOOM).
enum TitlebarDoubleClickAction: Sendable, Equatable {
    /// Zoom, and Fill: a Kite window's zoomed frame is its screen's whole visible frame (no
    /// `windowWillUseStandardFrame`), which is what Fill gives; a second double click puts the window back in both.
    case zoom
    case minimize
    case none

    /// The system's keys and values (global domain, the same lookup AppKit makes for a real title bar).
    enum SystemKey {
        static let action = "AppleActionOnDoubleClick"
        /// The key before macOS 10.11 (`true`: minimize); read only when `action` is not set.
        static let legacyMinimize = "AppleMiniaturizeOnDoubleClick"
    }

    enum SystemValue {
        static let zoom = "Maximize"
        static let fill = "Fill"
        static let minimize = "Minimize"
        static let none = "None"
    }

    /// The action for the stored values: `action` first, then the old minimize flag, else Zoom (the system default).
    /// An unknown value counts as the default, as System Settings shows it.
    static func resolve(action: String?, legacyMinimize: Bool) -> TitlebarDoubleClickAction {
        switch action {
        case SystemValue.zoom, SystemValue.fill: .zoom
        case SystemValue.minimize: .minimize
        case SystemValue.none: .none
        case nil: legacyMinimize ? .minimize : .zoom
        default: .zoom
        }
    }

    /// Reads the system's values fresh at each click. `UserDefaults` keeps the domains it read in the process, so a
    /// change made in System Settings while Kite runs was missed (hosted Z29, run 48328059637: the double click still
    /// zoomed after Minimize was set). Synchronizing the app's and the global domain first makes the lookup ask the
    /// preferences daemon again; the lookup then walks the app's search list, which ends in the global domain.
    static func currentSystem() -> TitlebarDoubleClickAction {
        let app = kCFPreferencesCurrentApplication
        // The Bool only says whether the sync reached the daemon; on false the lookup below reads the last values,
        // which is all a click can do.
        _ = CFPreferencesAppSynchronize(app)
        _ = CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        return resolve(
            action: CFPreferencesCopyAppValue(SystemKey.action as CFString, app) as? String,
            legacyMinimize: CFPreferencesCopyAppValue(SystemKey.legacyMinimize as CFString, app) as? Bool ?? false
        )
    }

    /// The stored action name as read now (Debug trace only: an action name, no other preference content).
    static func systemRawValue() -> String? {
        CFPreferencesCopyAppValue(SystemKey.action as CFString, kCFPreferencesCurrentApplication) as? String
    }

    /// Reads the current values from `defaults` (the app's search list ends in the global domain).
    static func current(in defaults: UserDefaults) -> TitlebarDoubleClickAction {
        resolve(
            action: defaults.string(forKey: SystemKey.action),
            legacyMinimize: defaults.bool(forKey: SystemKey.legacyMinimize)
        )
    }
}
