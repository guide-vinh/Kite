import Testing

/// A mode-independent step-10 "Brief sequences" row: the input round B must drive and the literal PTY bytes.
public struct IMEBriefSequence: Sendable, CustomTestStringConvertible {
    public let name: String
    public let input: IMEBriefInput
    public let bytes: [UInt8]

    public init(_ name: String, _ input: IMEBriefInput, _ bytes: [UInt8]) {
        self.name = name
        self.input = input
        self.bytes = bytes
    }

    public var testDescription: String {
        name
    }
}
