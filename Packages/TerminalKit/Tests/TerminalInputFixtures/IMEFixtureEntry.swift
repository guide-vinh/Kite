import Testing

/// One of the 48 step-10 runs: a push run in one keyboard mode with one event builder, under a stable name.
public struct IMEFixtureEntry: Sendable, CustomTestStringConvertible {
    public let name: String
    public let mode: IMEKeyboardMode
    public let builder: IMEEventBuilder
    public let run: IMEPushRun

    public init(_ name: String, _ mode: IMEKeyboardMode, _ builder: IMEEventBuilder, _ run: IMEPushRun) {
        self.name = name
        self.mode = mode
        self.builder = builder
        self.run = run
    }

    public var testDescription: String {
        name
    }
}
