import CoreKit
import SwiftTerm
import TerminalCore

/// The Settings cursor (`TerminalCursorSetting`) in each engine's own terms, and SwiftTerm's steady form of a style
/// (Reduce Motion).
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

    /// SwiftTerm's style for `setting`.
    static func swiftTermStyle(_ setting: TerminalCursorSetting) -> CursorStyle {
        switch (setting.shape, setting.blinks) {
        case (.block, true): .blinkBlock
        case (.block, false): .steadyBlock
        case (.bar, true): .blinkBar
        case (.bar, false): .steadyBar
        case (.underline, true): .blinkUnderline
        case (.underline, false): .steadyUnderline
        }
    }

    /// `style` with the same shape, not blinking.
    static func steady(_ style: CursorStyle) -> CursorStyle {
        switch style {
        case .blinkBlock, .steadyBlock: .steadyBlock
        case .blinkBar, .steadyBar: .steadyBar
        case .blinkUnderline, .steadyUnderline: .steadyUnderline
        }
    }

    /// SwiftTerm's style for DECSCUSR `number` 1–6 (as SwiftTerm's own `cmdSetCursorStyle` sets it); `nil` for 0,
    /// which means the user's setting, and for any other number.
    static func swiftTermStyle(decscusr number: Int) -> CursorStyle? {
        switch number {
        case 1: .blinkBlock
        case 2: .steadyBlock
        case 3: .blinkUnderline
        case 4: .steadyUnderline
        case 5: .blinkBar
        case 6: .steadyBar
        default: nil
        }
    }
}
