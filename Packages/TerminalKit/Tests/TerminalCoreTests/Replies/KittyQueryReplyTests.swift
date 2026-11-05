@testable import TerminalCore
import Testing

/// TE-SEQ-37 until Q4 (brief T14): a kitty-aware program probes with `CSI ? u` followed by DA1 (`CSI c`) and takes
/// "only the DA1 reply" as "no kitty keyboard protocol". The replies are exactly what `CSI c` alone gives (taken from a
/// fresh emulator, never a copied constant), whole, split at every offset and one byte at a time, with or without a
/// kitty push (`CSI > 1 u`) first; the screen and modes end exactly as after `CSI c` alone.
struct KittyQueryReplyTests {
    private typealias Probe = ReplyProbe

    /// Some state first, so an unexpected cursor move or mode change would show in the comparison.
    private static let prefix = Probe.csi("2;3H") + Probe.csi("1;31m") + ScreenInput.text("ab")
    private static let deviceAttributes = Probe.csi("c")
    private static let kittyQuery = Probe.csi("?u")
    private static let kittyPush = Probe.csi(">1u")

    /// The probes: the query alone before DA1, and a push then the query before DA1.
    static let probes: [(name: String, bytes: [UInt8])] = [
        ("query then DA1", kittyQuery + deviceAttributes),
        ("push, query then DA1", kittyPush + kittyQuery + deviceAttributes),
    ]

    /// The emulator after `prefix` + `CSI c` alone: its replies, screen text and modes.
    private static func reference() -> (replies: [UInt8], screen: String, modes: TerminalModes) {
        var emulator = TerminalEmulator(columns: 20, rows: 6)
        emulator.feed(prefix + deviceAttributes)
        return (emulator.takeReplies(), TerminalScreenSnapshot.text(of: emulator.screen), emulator.screen.modes)
    }

    @Test func referenceIsTheDeviceAttributesReply() {
        let reference = Self.reference()
        #expect(reference.replies == Probe.replies(to: Self.deviceAttributes))
        #expect(!reference.replies.isEmpty)
    }

    @Test(arguments: 0 ..< probes.count)
    func onlyDeviceAttributesIsAnsweredInOneFeed(index: Int) {
        let (name, probe) = Self.probes[index]
        let reference = Self.reference()
        var emulator = TerminalEmulator(columns: 20, rows: 6)
        emulator.feed(Self.prefix + probe)
        #expect(emulator.takeReplies() == reference.replies, "\(name)")
        #expect(TerminalScreenSnapshot.text(of: emulator.screen) == reference.screen, "\(name)")
        #expect(emulator.screen.modes == reference.modes, "\(name)")
    }

    @Test(arguments: 0 ..< probes.count)
    func onlyDeviceAttributesIsAnsweredForEverySplit(index: Int) {
        let (name, probe) = Self.probes[index]
        let reference = Self.reference()
        let input = Self.prefix + probe
        for offset in 0 ... input.count {
            var emulator = TerminalEmulator(columns: 20, rows: 6)
            emulator.feed(input[..<offset])
            emulator.feed(input[offset...])
            #expect(emulator.takeReplies() == reference.replies, "\(name), split at \(offset)")
            #expect(TerminalScreenSnapshot.text(of: emulator.screen) == reference.screen, "\(name), \(offset)")
            #expect(emulator.screen.modes == reference.modes, "\(name), split at \(offset)")
        }
    }

    @Test(arguments: 0 ..< probes.count)
    func onlyDeviceAttributesIsAnsweredByteByByte(index: Int) {
        let (name, probe) = Self.probes[index]
        let reference = Self.reference()
        var emulator = TerminalEmulator(columns: 20, rows: 6)
        for byte in Self.prefix + probe {
            emulator.feed([byte])
        }
        #expect(emulator.takeReplies() == reference.replies, "\(name)")
        #expect(TerminalScreenSnapshot.text(of: emulator.screen) == reference.screen, "\(name)")
        #expect(emulator.screen.modes == reference.modes, "\(name)")
    }
}
