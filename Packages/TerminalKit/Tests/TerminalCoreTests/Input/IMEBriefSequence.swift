import Testing

/// A mode-independent step-10 "Brief sequences" row: the input round B must drive and the literal PTY bytes.
struct IMEBriefSequence: Sendable, CustomTestStringConvertible {
    let name: String
    let input: IMEBriefInput
    let bytes: [UInt8]

    init(_ name: String, _ input: IMEBriefInput, _ bytes: [UInt8]) {
        self.name = name
        self.input = input
        self.bytes = bytes
    }

    var testDescription: String {
        name
    }
}
