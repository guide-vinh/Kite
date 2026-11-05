import Foundation

extension ParserState {
    /// The "ESC seen" sub-state of a string state, or `nil` when this is not a string state.
    var stringEscapeState: ParserState? {
        switch self {
        case .oscString: .oscStringEscape
        case .dcsPassthrough: .dcsPassthroughEscape
        case .dcsIgnore: .dcsIgnoreEscape
        case .sosPmApcString: .sosPmApcStringEscape
        default: nil
        }
    }
}
