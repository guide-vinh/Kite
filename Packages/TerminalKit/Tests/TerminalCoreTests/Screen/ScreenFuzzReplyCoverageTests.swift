@testable import TerminalCore
import Testing

/// The reply invariants are not vacuous: the grammar fuzz inputs do produce replies and do carry the marker, and the
/// invariant check catches a reply that holds it.
struct ScreenFuzzReplyCoverageTests {
    private static let sampledInputs = 40

    @Test func grammarInputsProduceRepliesAndCarryTheMarker() {
        let marker = Array(ScreenGrammarGenerator.ReplyConstants.marker.utf8)
        var replyBytes = 0
        var markedInputs = 0
        for index in 0 ..< Self.sampledInputs {
            let seed = FuzzConfiguration.seed(base: ScreenFuzzConfiguration.grammarSeed, index: index)
            var generator = ScreenGrammarGenerator(seed: seed)
            var emulator = ScreenFuzzConfiguration.emulator(columns: 80, rows: 24)
            for case let .bytes(bytes) in generator.makeSteps() {
                if ReplyProbe.contains(bytes, marker) {
                    markedInputs += 1
                }
                emulator.feed(bytes)
            }
            replyBytes += emulator.takeReplies().count
        }
        #expect(replyBytes > 0)
        #expect(markedInputs > 0)
    }

    @Test func invariantRejectsAForeignReplyByte() {
        let identity = TerminalIdentity(name: "Wx", version: "1")
        var emulator = TerminalEmulator(
            columns: 10,
            rows: 3,
            configuration: TerminalEmulatorConfiguration(identity: identity)
        )
        emulator.feed(ReplyProbe.csi(">q"))
        var all: [UInt8] = []
        #expect(ScreenFuzzInvariants.takeReplies(from: &emulator, into: &all) != nil)
        emulator.feed(ReplyProbe.csi("6n"))
        #expect(ScreenFuzzInvariants.takeReplies(from: &emulator, into: &all) == nil)
    }
}
