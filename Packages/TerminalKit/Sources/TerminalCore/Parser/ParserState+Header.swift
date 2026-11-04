import Foundation

extension ParserState {
    /// The header phase of a CSI or DCS header state (`.ignore` for any other state).
    var headerPhase: HeaderPhase {
        switch self {
        case .csiEntry, .dcsEntry: .entry
        case .csiParam, .dcsParam: .param
        case .csiIntermediate, .dcsIntermediate: .intermediate
        default: .ignore
        }
    }

    /// The CSI state for a header phase.
    static func csi(_ phase: HeaderPhase) -> ParserState {
        switch phase {
        case .entry: .csiEntry
        case .param: .csiParam
        case .intermediate: .csiIntermediate
        case .ignore: .csiIgnore
        }
    }

    /// The DCS state for a header phase; an invalid header ignores the whole string.
    static func dcs(_ phase: HeaderPhase) -> ParserState {
        switch phase {
        case .entry: .dcsEntry
        case .param: .dcsParam
        case .intermediate: .dcsIntermediate
        case .ignore: .dcsIgnore
        }
    }
}
