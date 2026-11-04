import Foundation

/// Focus in/out reports for mode 1004 (TE-IN-13).
public enum FocusEncoder {
    /// `CSI I`: the terminal gained focus.
    private static let focusInFinal = UInt8(ascii: "I")
    /// `CSI O`: the terminal lost focus.
    private static let focusOutFinal = UInt8(ascii: "O")

    /// `CSI I` / `CSI O` when mode 1004 is on, otherwise `[]`.
    public static func encode(focused: Bool, reportingEnabled: Bool) -> [UInt8] {
        guard reportingEnabled else {
            return []
        }
        return InputByte.csi + [focused ? focusInFinal : focusOutFinal]
    }
}
