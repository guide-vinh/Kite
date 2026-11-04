import Foundation

/// A control sequence introduced by `CSI` (7-bit form `ESC [`).
public struct CSISequence: Sendable, Equatable {
    /// One of `<` `=` `>` `?` (0x3C–0x3F) when it is the first byte after `CSI`.
    public var privateMarker: UInt8?
    public var parameters: [CSIParameter]
    public var intermediates: [UInt8]
    public var final: UInt8

    public init(
        privateMarker: UInt8? = nil,
        parameters: [CSIParameter] = [],
        intermediates: [UInt8] = [],
        final: UInt8
    ) {
        self.privateMarker = privateMarker
        self.parameters = parameters
        self.intermediates = intermediates
        self.final = final
    }
}
