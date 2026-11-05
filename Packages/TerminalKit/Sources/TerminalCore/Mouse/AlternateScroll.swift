import Foundation

/// Alternate scroll (DEC private mode 1007, brief T11 A5, TE-IN-08): on the alternate screen with no mouse tracking,
/// the wheel sends cursor up/down keys so a pager (less, man, git) scrolls.
public enum AlternateScroll {
    /// True when the wheel sends cursor keys: the alternate screen is shown, mode 1007 is set and mouse tracking is
    /// off.
    public static func isActive(modes: TerminalModes, isAlternateScreen: Bool) -> Bool {
        isAlternateScreen && modes.alternateScroll && modes.mouseTracking == .off
    }

    /// `|lines|` cursor-up presses for `lines > 0` (wheel up) or cursor-down presses for `lines < 0`, in the form
    /// DECCKM selects (`KeyEncoder`), at most `TerminalLimits.maxAlternateScrollLines` presses; `[]` for 0.
    public static func encode(lines: Int, modes: TerminalModes) -> [UInt8] {
        let count = min(lines.magnitude, UInt(TerminalLimits.maxAlternateScrollLines))
        guard count > 0 else {
            return []
        }
        let options = KeyEncodingOptions(applicationCursorKeys: modes.applicationCursorKeys)
        let press = KeyEncoder.encode(KeyEvent(key: lines > 0 ? .up : .down), options: options)
        return Array(repeatElement(press, count: Int(count)).joined())
    }
}
