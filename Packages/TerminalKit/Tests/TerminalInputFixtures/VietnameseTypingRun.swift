import Testing

/// One word typed through OpenKey's backspace-replace path: the events, and the word the line must end up holding.
public struct VietnameseTypingRun: Sendable, CustomTestStringConvertible {
    public let name: String
    public let word: String
    public let steps: [IMEStep]

    public init(_ name: String, word: String, steps: [IMEStep]) {
        self.name = name
        self.word = word
        self.steps = steps
    }

    public var testDescription: String {
        name
    }

    /// The bytes a correct terminal sends for the run: text as UTF-8, each Backspace as DEL.
    public var bytes: [UInt8] {
        steps.flatMap { step -> [UInt8] in
            switch step {
            case let .physical(text, _), let .synthetic(text):
                Array(text.utf8)
            case let .backspace(count):
                Array(repeating: VietnameseTypingFixture.delete, count: count)
            }
        }
    }
}
