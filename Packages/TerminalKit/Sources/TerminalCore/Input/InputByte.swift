import Foundation

/// Named byte values used by the input encoders (xterm ctlseqs; DEC VT220).
enum InputByte {
    /// NUL.
    static let nul: UInt8 = 0x00
    /// BS.
    static let backspace: UInt8 = 0x08
    /// HT (Tab).
    static let tab: UInt8 = 0x09
    /// LF.
    static let lineFeed: UInt8 = 0x0A
    /// CR.
    static let carriageReturn: UInt8 = 0x0D
    /// ESC.
    static let esc: UInt8 = 0x1B
    /// DEL.
    static let delete: UInt8 = 0x7F
    /// Masks an ASCII letter to its Control code (`a`/`A` → 0x01).
    static let controlMask: UInt8 = 0x1F
    /// `[`: the second byte of CSI.
    static let csiIntroducer = UInt8(ascii: "[")
    /// `O`: the second byte of SS3.
    static let ss3Introducer = UInt8(ascii: "O")
    /// `;` between parameters.
    static let parameterSeparator = UInt8(ascii: ";")
    /// `~`: the final byte of VT220-style keys and bracketed-paste markers.
    static let tilde = UInt8(ascii: "~")

    /// `ESC [`.
    static let csi: [UInt8] = [esc, csiIntroducer]
    /// `ESC O`.
    static let ss3: [UInt8] = [esc, ss3Introducer]
}
