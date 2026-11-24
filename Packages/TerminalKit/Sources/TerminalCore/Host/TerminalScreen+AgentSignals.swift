/// OSC 9 (notification text or `9;4` progress) and OSC 777 (`notify`), step 50 A3: queued for the host whole, on the
/// normal and the alternate screen alike (agents run full-screen). TerminalKit parses them.
extension TerminalScreen {
    mutating func queueAgentPayload(number: Int, argument: ArraySlice<UInt8>) -> SequenceOutcome {
        host.queueAgentPayload(TerminalAgentPayload(number: number, bytes: Array(argument)))
        return .handled
    }
}
