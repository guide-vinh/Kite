@testable import TerminalKit

extension GridInputHarness {
    /// A harness whose program has pushed `mode` (the SwiftTerm tests' `TerminalKeyboardMode`, so the own view's ports
    /// run the same modes, `kittyThirtyOne` included). The emulator has no kitty keyboard mode yet (T14), so the
    /// sequence is fed and the bytes must stay those of the legacy mode.
    static func make(_ mode: TerminalKeyboardMode) throws -> GridInputHarness {
        let harness = try GridInputHarness()
        if let push = mode.pushSequence {
            harness.feed(push)
        }
        return harness
    }
}
