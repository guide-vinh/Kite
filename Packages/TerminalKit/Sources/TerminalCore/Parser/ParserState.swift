import Foundation

/// States of the DEC/ANSI parser state diagram, plus one "ESC seen" sub-state per string state that waits for the
/// `\` of ST (ADR 0031 D3, TE-PAR-01).
enum ParserState: Sendable, Equatable {
    case ground
    case escape
    case escapeIntermediate
    case csiEntry
    case csiParam
    case csiIntermediate
    case csiIgnore
    case dcsEntry
    case dcsParam
    case dcsIntermediate
    case dcsPassthrough
    case dcsIgnore
    case oscString
    case sosPmApcString
    /// ESC seen inside an OSC string.
    case oscStringEscape
    /// ESC seen inside DCS data.
    case dcsPassthroughEscape
    /// ESC seen inside an ignored DCS.
    case dcsIgnoreEscape
    /// ESC seen inside an SOS, PM or APC string.
    case sosPmApcStringEscape
}
