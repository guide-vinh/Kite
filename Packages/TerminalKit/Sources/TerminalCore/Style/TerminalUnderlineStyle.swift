import Foundation

/// The underline of a cell: SGR 4, 21 and the `4:n` sub-parameter forms (xterm `ctlseqs`, TE-SEQ-22).
public enum TerminalUnderlineStyle: UInt8, Sendable {
    case none
    case single
    case double
    case curly
    case dotted
    case dashed
}
