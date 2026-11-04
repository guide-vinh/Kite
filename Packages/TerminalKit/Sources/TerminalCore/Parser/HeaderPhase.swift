import Foundation

/// The shared phases of a CSI sequence and a DCS header: entry, param, intermediate and ignore.
enum HeaderPhase: Sendable, Equatable {
    case entry
    case param
    case intermediate
    case ignore
}
