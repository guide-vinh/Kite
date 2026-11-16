import TerminalCore
import Testing

/// Step 50 A3, Kite engine core: OSC 9 and OSC 777 payloads reach the host whole (BEL and ST, split anywhere, on the
/// alternate screen too), in order, capped at `TerminalLimits.maxPendingAgentPayloads`; taking the changes empties
/// them. Parsing is TerminalKit's (`TerminalAgentSignalParserTests`).
struct AgentPayloadQueueTests {
    private static func bytes(_ text: String) -> [UInt8] {
        Array(text.utf8)
    }

    @Test(arguments: [true, false])
    func osc9ReachesTheHostWithEitherTerminator(bel: Bool) {
        var emulator = OSCInput.emulator(bel ? OSCInput.bel("9;4;1;50") : OSCInput.st("9;4;1;50"))
        let changes = emulator.takeHostChanges()
        #expect(changes.agentPayloads == [TerminalAgentPayload(number: 9, bytes: Self.bytes("4;1;50"))])
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.takeHostChanges().agentPayloads.isEmpty)
    }

    @Test func osc777KeepsEverySemicolonOfItsBody() {
        var emulator = OSCInput.emulator(OSCInput.bel("777;notify;Title;a;b;c"))
        #expect(emulator.takeHostChanges().agentPayloads == [
            TerminalAgentPayload(number: 777, bytes: Self.bytes("notify;Title;a;b;c")),
        ])
    }

    @Test func aSequenceSplitOverChunksArrivesOnce() {
        let input = OSCInput.st("9;Build done") + OSCInput.bel("9;4;0")
        for cut in 1 ..< input.count {
            var emulator = OSCInput.emulator([])
            emulator.feed(Array(input[..<cut]))
            emulator.feed(Array(input[cut...]))
            #expect(emulator.takeHostChanges().agentPayloads == [
                TerminalAgentPayload(number: 9, bytes: Self.bytes("Build done")),
                TerminalAgentPayload(number: 9, bytes: Self.bytes("4;0")),
            ], "cut at \(cut)")
        }
    }

    @Test func theAlternateScreenQueuesToo() {
        let alternate: [UInt8] = [0x1B] + Self.bytes("[?1049h")
        var emulator = OSCInput.emulator(alternate + OSCInput.bel("9;4;3"))
        #expect(emulator.takeHostChanges().agentPayloads.count == 1)
    }

    @Test func aFloodIsCapped() {
        let input = (0 ..< TerminalLimits.maxPendingAgentPayloads * 2).flatMap { _ in OSCInput.bel("9;ping") }
        var emulator = OSCInput.emulator(input)
        #expect(emulator.takeHostChanges().agentPayloads.count == TerminalLimits.maxPendingAgentPayloads)
    }

    @Test func theBelThatEndsTheStringIsNoBell() {
        var emulator = OSCInput.emulator(OSCInput.bel("9;hello"))
        #expect(emulator.takeHostChanges().bellCount == 0)
    }
}
