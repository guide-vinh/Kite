import Foundation

/// How a control string ended: with BEL (OSC only) or with ST (`ESC \`).
public enum StringTerminator: Sendable, Equatable {
    case bel
    case st
}
