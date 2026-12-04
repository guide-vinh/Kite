import CoreKit
import TerminalCore

/// The Settings cursor (`TerminalCursorSetting`) in the engine's own terms.
enum TerminalCursorStyleMapping {
    /// The Kite engine's DECSCUSR style for `setting` (its configured default, which `CSI 0 SP q` returns to).
    static func screenStyle(_ setting: TerminalCursorSetting) -> ScreenCursorStyle {
        let shape: ScreenCursorShape = switch setting.shape {
        case .block: .block
        case .bar: .bar
        case .underline: .underline
        }
        return ScreenCursorStyle(shape: shape, blinking: setting.blinks)
    }
}
