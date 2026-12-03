@testable import TerminalKit

extension KiteTerminalSeams {
    /// The app's seams with Reduce Motion off whatever the machine says (CLAUDE.md §8: a CI image may have it on).
    /// A test of Reduce Motion sets `reduceMotion` itself.
    static var machineIndependent: KiteTerminalSeams {
        var seams = KiteTerminalSeams()
        seams.reduceMotion = { false }
        return seams
    }
}
