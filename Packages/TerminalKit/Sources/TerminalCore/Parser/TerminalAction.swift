import Foundation

/// One typed action produced by `VTParser` from the raw byte stream (ADR 0031 D3).
public enum TerminalAction: Sendable, Equatable {
    /// A run of printable scalars, in order (named `printRun` so the forbidden-pattern grep for print calls stays
    /// clean).
    case printRun([Unicode.Scalar])
    /// A C0 control byte (0x00–0x1F) to execute.
    case execute(UInt8)
    /// An escape sequence: `ESC` intermediates final.
    case esc(EscSequence)
    /// A control sequence: `CSI` parameters intermediates final.
    case csi(CSISequence)
    /// An operating system command string.
    case osc(OSCString)
    /// A device control string.
    case dcs(DCSString)
}
