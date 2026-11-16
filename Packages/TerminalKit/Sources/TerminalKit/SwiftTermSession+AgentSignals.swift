import CoreKit
import SwiftTerm

/// OSC 9 and OSC 777 on the SwiftTerm engine (step 50 A3). Kite's handlers replace SwiftTerm's own: its OSC 9;4
/// progress bar at the top of the view never shows (Supervisor decision 2, 2026-11-15), its plain OSC 9 fallback and
/// its no-op 777 `notify` are never reached. Both payloads go through `TerminalAgentSignalParser`, as on Kite's
/// terminal; signals are handed on after each chunk (`TerminalAgentSignalRelay.flush`).
public extension SwiftTermSession {
    var onAgentSignal: (@MainActor (TerminalAgentSignal) -> Void)? {
        get { agentSignals.onSignal }
        set { agentSignals.onSignal = newValue }
    }
}

extension SwiftTermSession {
    /// Registers Kite's OSC 9 and 777 handlers. SwiftTerm calls them on the main thread while it feeds output.
    func registerAgentSignalHandlers(on view: KiteTerminalView) {
        let terminal = view.getTerminal()
        for number in [TerminalAgentSignalParser.notificationNumber, TerminalAgentSignalParser.notifyNumber] {
            terminal.registerOscHandler(code: number) { [weak self] payload in
                MainActor.assumeIsolated {
                    self?.agentSignals.receive(number: number, payload: payload)
                }
            }
        }
    }
}
