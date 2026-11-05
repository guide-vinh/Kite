import Foundation

/// A device control string: a CSI-like header followed by raw data up to ST.
public struct DCSString: Sendable, Equatable {
    /// One of `<` `=` `>` `?` (0x3C–0x3F) when it is the first byte after `DCS`.
    public var privateMarker: UInt8?
    public var parameters: [CSIParameter]
    public var intermediates: [UInt8]
    public var final: UInt8
    /// The raw bytes between the final byte and ST.
    public var data: [UInt8]

    public init(
        privateMarker: UInt8? = nil,
        parameters: [CSIParameter] = [],
        intermediates: [UInt8] = [],
        final: UInt8,
        data: [UInt8] = []
    ) {
        self.privateMarker = privateMarker
        self.parameters = parameters
        self.intermediates = intermediates
        self.final = final
        self.data = data
    }
}
