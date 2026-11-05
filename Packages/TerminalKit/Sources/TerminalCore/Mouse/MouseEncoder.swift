import Foundation

/// Turns a mouse event plus the terminal's modes into the report a program asked for (brief T11 A4, TE-IN-07,
/// ADR 0031 D7). Pure: no state. Codes and formats from xterm `ctlseqs` "Mouse Tracking".
///
/// - Tracking `.off`: nothing. `.normal` (1000): presses, releases and wheel steps. `.buttonEvent` (1002): also motion
///   while a button is held. `.anyEvent` (1003): all motion (no button = code 3).
/// - Button code: left 0, middle 1, right 2, wheel up/down/left/right 64/65/66/67; plus 4 for Shift, 8 for Meta, 16
///   for Control, and 32 for motion.
/// - SGR (1006): `CSI < code ; column+1 ; row+1 M` for presses, motion and wheel; `m` for a release, with the
///   released button's code.
/// - Legacy: `CSI M` then `32 + code`, `32 + column + 1`, `32 + row + 1` as single bytes; a release uses code 3. An
///   event whose column + 1 or row + 1 is over 223 is not reported (one byte cannot hold it, ADR 0031 D7).
public enum MouseEncoder {
    /// Largest 1-based coordinate the legacy encoding can carry in one byte (255 − 32).
    public static let maxLegacyCoordinate = 223
    /// Added to every legacy byte so it is printable.
    private static let legacyOffset = 32
    /// Legacy release code (which button went up is not encoded).
    private static let legacyReleaseCode = 3
    private static let leftCode = 0
    private static let middleCode = 1
    private static let rightCode = 2
    /// Code of motion without a button.
    private static let noButtonCode = 3
    private static let shiftBit = 4
    private static let metaBit = 8
    private static let controlBit = 16
    private static let motionBit = 32
    private static let wheelBase = 64
    /// `<`: SGR report prefix.
    private static let sgrPrefix = UInt8(ascii: "<")
    /// `M`: final byte of a press (both encodings) and the legacy prefix.
    private static let pressFinal = UInt8(ascii: "M")
    /// `m`: final byte of an SGR release.
    private static let releaseFinal = UInt8(ascii: "m")

    /// The bytes to write to the PTY, or `nil` when the event is not reported (tracking off, a kind the mode does
    /// not report, a button that does not fit the kind, a negative position, or a legacy coordinate over 223).
    public static func encode(_ event: MouseEvent, modes: TerminalModes) -> [UInt8]? {
        guard event.column >= 0, event.row >= 0, isReported(event, tracking: modes.mouseTracking) else {
            return nil
        }
        let code = buttonCode(event.button)
        let flags = modifierBits(event.modifiers) + (event.kind == .motion ? motionBit : 0)
        switch modes.mouseEncoding {
        case .sgr:
            return sgr(code: code + flags, event: event)
        case .legacy:
            let legacyCode = event.kind == .release ? legacyReleaseCode : code
            return legacy(code: legacyCode + flags, event: event)
        }
    }

    /// True when `tracking` reports events of this kind with this button.
    private static func isReported(_ event: MouseEvent, tracking: MouseTrackingMode) -> Bool {
        switch event.kind {
        case .press, .release:
            tracking != .off && event.button.isPressable
        case .wheel:
            tracking != .off && event.button.isWheel
        case .motion:
            switch tracking {
            case .off, .normal: false
            case .buttonEvent: event.button.isPressable
            case .anyEvent: event.button.isPressable || event.button == .none
            }
        }
    }

    /// The button's code without modifiers and motion.
    private static func buttonCode(_ button: MouseButton) -> Int {
        switch button {
        case .left: leftCode
        case .middle: middleCode
        case .right: rightCode
        case .none: noButtonCode
        case .wheelUp: wheelBase
        case .wheelDown: wheelBase + 1
        case .wheelLeft: wheelBase + 2
        case .wheelRight: wheelBase + 3
        }
    }

    private static func modifierBits(_ modifiers: MouseModifiers) -> Int {
        (modifiers.contains(.shift) ? shiftBit : 0)
            + (modifiers.contains(.meta) ? metaBit : 0)
            + (modifiers.contains(.control) ? controlBit : 0)
    }

    /// `CSI < code ; x ; y M|m` with 1-based coordinates.
    private static func sgr(code: Int, event: MouseEvent) -> [UInt8] {
        let final = event.kind == .release ? releaseFinal : pressFinal
        return InputByte.csi + [sgrPrefix] + KeyEncoder.decimal(code) + [InputByte.parameterSeparator]
            + KeyEncoder.decimal(event.column + 1) + [InputByte.parameterSeparator]
            + KeyEncoder.decimal(event.row + 1) + [final]
    }

    /// `CSI M Cb Cx Cy`, or `nil` when a coordinate does not fit.
    private static func legacy(code: Int, event: MouseEvent) -> [UInt8]? {
        let column = event.column + 1
        let row = event.row + 1
        guard column <= maxLegacyCoordinate, row <= maxLegacyCoordinate else {
            return nil
        }
        let bytes = [code, column, row].map { UInt8(truncatingIfNeeded: legacyOffset + $0) }
        return InputByte.csi + [pressFinal] + bytes
    }
}
