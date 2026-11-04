import Foundation

extension SequenceCollector {
    /// Collects one parameter or intermediate byte (0x20–0x3F) of a CSI sequence or DCS header and returns the next
    /// phase. A private marker counts only as the first byte; anywhere else, and a parameter byte after an
    /// intermediate, make the sequence invalid (TE-PAR-06).
    mutating func collectHeaderByte(_ byte: UInt8, in phase: HeaderPhase) -> HeaderPhase {
        let isIntermediate = ParserByte.intermediateRange.contains(byte)
        let isMarker = ParserByte.privateMarkerRange.contains(byte)
        switch phase {
        case .entry where isMarker:
            setPrivateMarker(byte)
            return .param
        case .entry, .param:
            if isMarker {
                return .ignore
            }
            if isIntermediate {
                collectIntermediate(byte)
                return .intermediate
            }
            collectParameter(byte)
            return .param
        case .intermediate:
            guard isIntermediate else {
                return .ignore
            }
            collectIntermediate(byte)
            return .intermediate
        case .ignore:
            return .ignore
        }
    }
}
