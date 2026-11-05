import Foundation

/// An escape sequence: `ESC`, zero or more intermediate bytes (0x20–0x2F) and a final byte (0x30–0x7E).
public struct EscSequence: Sendable, Equatable {
    public var intermediates: [UInt8]
    public var final: UInt8

    public init(intermediates: [UInt8] = [], final: UInt8) {
        self.intermediates = intermediates
        self.final = final
    }
}
