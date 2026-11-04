import Testing

/// A byte stream and the actions it must produce, in `ActionFormatter` text, after coalescing print runs.
struct ParserFixture: Sendable, CustomTestStringConvertible {
    let name: String
    let bytes: [UInt8]
    let expected: [String]
    /// False for fixtures that deliberately end inside a sequence or a partial UTF-8 character.
    let endsInGround: Bool

    init(_ name: String, _ parts: [[UInt8]], _ expected: [String], endsInGround: Bool = true) {
        self.name = name
        bytes = parts.flatMap(\.self)
        self.expected = expected
        self.endsInGround = endsInGround
    }

    var testDescription: String {
        name
    }
}
