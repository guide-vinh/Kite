import CoreKit

/// One session's agent signals on their way to `TerminalSession.onAgentSignal` (step 50 A3). Signals parsed while an
/// engine feeds a chunk are held and handed on after it (`flush`), never from inside the engine's parser; the chunk
/// itself is one `.output`.
@MainActor
final class TerminalAgentSignalRelay {
    var onSignal: (@MainActor (TerminalAgentSignal) -> Void)?
    private var pending: [TerminalAgentSignal] = []

    /// Parses an OSC 9 or 777 payload and holds its signal, if any.
    func receive(number: Int, payload: ArraySlice<UInt8>) {
        guard let signal = TerminalAgentSignalParser.parse(number: number, payload: payload) else {
            return
        }
        pending.append(signal)
    }

    /// After a chunk: the held signals in order, then `.output`.
    func flush() {
        let signals = pending
        pending = []
        for signal in signals {
            onSignal?(signal)
        }
        onSignal?(.output)
    }
}
