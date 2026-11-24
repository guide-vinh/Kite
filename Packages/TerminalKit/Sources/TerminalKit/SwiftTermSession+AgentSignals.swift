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
    /// Takes the OSC 9 and 777 the view's `agentOSCFilter` removes (step 50 follow-up f1), and registers Kite's OSC 9
    /// and 777 handlers in SwiftTerm for any it still parses (a sequence over `maxHeldAgentOSCBytes`), so its own
    /// progress bar never shows. Both run on the main thread while the view feeds output.
    func registerAgentSignalHandlers(on view: KiteTerminalView) {
        view.onAgentOSC = { [weak self] number, payload in
            self?.agentSignals.receive(number: number, payload: payload)
        }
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
