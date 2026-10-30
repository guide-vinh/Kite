import AppKit

/// What a double-click on a window's title bar does, per the system setting (Desktop & Dock › "Double-click a window's
/// title bar to"). AppKit runs the action itself on the main column's top row (`WindowDragView`); tests read the
/// setting to know which outcome to expect on the machine they run on.
enum TitlebarDoubleClickAction: Sendable, Equatable {
    case zoom
    case minimize
    case none

    /// The global-domain key holding the setting ("Maximize", "Minimize", "Fill", "None").
    static let actionKey = "AppleActionOnDoubleClick"
    /// The older Boolean key ("minimize on double-click"), still honoured when the newer key is absent.
    static let legacyMinimizeKey = "AppleMiniaturizeOnDoubleClick"

    /// Parses the two preference values; without either, the system default (zoom).
    init(action: String?, legacyMinimize: Bool?) {
        switch action {
        case "Minimize": self = .minimize
        case "None": self = .none
        case "Maximize", "Fill": self = .zoom // "Fill" fills the screen: a frame change, like zoom.
        default: self = legacyMinimize == true ? .minimize : .zoom
        }
    }

    /// The current system setting, read from the global preferences domain (read-only).
    static func current() -> TitlebarDoubleClickAction {
        let action = CFPreferencesCopyAppValue(actionKey as CFString, kCFPreferencesAnyApplication) as? String
        let legacy = CFPreferencesCopyAppValue(legacyMinimizeKey as CFString, kCFPreferencesAnyApplication) as? Bool
        return TitlebarDoubleClickAction(action: action, legacyMinimize: legacy)
    }
}
