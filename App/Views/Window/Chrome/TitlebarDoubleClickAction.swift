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

    /// Reads the current values from `defaults` (the app's search list ends in the global domain).
    static func current(in defaults: UserDefaults) -> TitlebarDoubleClickAction {
        resolve(
            action: defaults.string(forKey: SystemKey.action),
            legacyMinimize: defaults.bool(forKey: SystemKey.legacyMinimize)
        )
    }
}
