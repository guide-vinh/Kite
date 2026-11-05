import SwiftTerm

/// The delegate of SwiftTerm's headless `Terminal` in the throughput comparison (brief T17 M1): replies to queries
/// are dropped (there is no process), every other callback keeps SwiftTerm's default.
final class TermPerfSwiftTermDelegate: SwiftTerm.TerminalDelegate {
    func send(source _: SwiftTerm.Terminal, data _: ArraySlice<UInt8>) {}
}
