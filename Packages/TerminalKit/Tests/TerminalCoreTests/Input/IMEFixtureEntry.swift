import Testing

/// One of the 48 step-10 runs: a push run in one keyboard mode with one event builder, under a stable name.
struct IMEFixtureEntry: Sendable, CustomTestStringConvertible {
    let name: String
    let mode: IMEKeyboardMode
    let builder: IMEEventBuilder
    let run: IMEPushRun

    init(_ name: String, _ mode: IMEKeyboardMode, _ builder: IMEEventBuilder, _ run: IMEPushRun) {
        self.name = name
        self.mode = mode
        self.builder = builder
        self.run = run
    }

    var testDescription: String {
        name
    }
}
