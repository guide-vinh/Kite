@testable import TerminalCore
import Testing

/// OSC 0 / 1 / 2 and the title stack `CSI 22 t` / `CSI 23 t` (TE-SEQ-26, -28, -29; brief T7 round B item 1).
struct TitleTests {
    private typealias Input = OSCInput

    @Test func oscZeroAndTwoSetTheSanitizedTitleWithEitherTerminator() {
        var emulator = Input.emulator(Input.bel("0;  first\u{202E} title "))
        #expect(emulator.title == "first title")
        #expect(emulator.takeHostChanges().title == "first title")
        emulator.feed(Input.st("2;second"))
        #expect(emulator.title == "second")
        #expect(emulator.takeHostChanges() == TerminalHostChanges(title: "second"))
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func iconNameIsIgnored() {
        var emulator = Input.emulator(Input.bel("1;icon"))
        #expect(emulator.title.isEmpty)
        #expect(emulator.takeHostChanges().title == nil)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func titleThatSanitizesToEmptyIsDroppedAndTheTitleStays() {
        var emulator = Input.emulator(Input.bel("2;kept"))
        _ = emulator.takeHostChanges()
        emulator.feed(Input.bel("2; \u{9B}\u{2066} ") + Input.bel("2;") + Input.bel("2"))
        #expect(emulator.title == "kept")
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
        #expect(emulator.ignoredSequenceCount == 3)
    }

    @Test func invalidUTF8IsReplacedNotDropped() {
        let emulator = Input.emulator(Input.raw(Array("2;a".utf8) + [0xFF] + Array("b".utf8)))
        #expect(emulator.title == "a\u{FFFD}b")
    }

    @Test func lastTitleWinsInOneTake() {
        var emulator = Input.emulator(Input.bel("2;one") + Input.bel("2;two"))
        #expect(emulator.takeHostChanges().title == "two")
    }

    @Test func pushAndPopRestoreTheTitle() {
        var emulator = Input.emulator(Input.bel("2;shell") + ScreenInput.csi("22;0t") + Input.bel("2;vim"))
        _ = emulator.takeHostChanges()
        emulator.feed(ScreenInput.csi("23;0t"))
        #expect(emulator.title == "shell")
        #expect(emulator.takeHostChanges().title == "shell")
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test(arguments: ["22t", "22;0t", "22;2t"])
    func pushTargetsTheWindowTitle(push: String) {
        let emulator = Input.emulator(Input.bel("2;a") + ScreenInput.csi(push))
        #expect(emulator.screen.titleStack == ["a"])
        #expect(emulator.ignoredSequenceCount == 0)
    }

    @Test func iconTargetIsHandledWithoutEffectAndOtherTargetsAreIgnored() {
        let emulator = Input.emulator(
            Input.bel("2;a") + ScreenInput.csi("22;1t") + ScreenInput.csi("23;1t") + ScreenInput.csi("22;3t")
        )
        #expect(emulator.screen.titleStack.isEmpty)
        #expect(emulator.title == "a")
        #expect(emulator.unhandledSequenceCount == 0)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func fullStackDropsTheOldestEntry() {
        var input: [UInt8] = []
        for index in 0 ... TerminalLimits.maxTitleStackDepth {
            input += Input.bel("2;t\(index)") + ScreenInput.csi("22t")
        }
        let emulator = Input.emulator(input)
        let expected = (1 ... TerminalLimits.maxTitleStackDepth).map { "t\($0)" }
        #expect(emulator.screen.titleStack == expected)
    }

    @Test func popOnAnEmptyStackDoesNothing() {
        var emulator = Input.emulator(Input.bel("2;a"))
        _ = emulator.takeHostChanges()
        emulator.feed(ScreenInput.csi("23t") + ScreenInput.csi("23;2t"))
        #expect(emulator.title == "a")
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test func poppingAnEmptyTitleClearsIt() {
        var emulator = Input.emulator(ScreenInput.csi("22;2t") + Input.bel("2;vim"))
        #expect(emulator.takeHostChanges().title == "vim")
        emulator.feed(ScreenInput.csi("23;2t"))
        #expect(emulator.title.isEmpty)
        #expect(emulator.takeHostChanges() == TerminalHostChanges(titleCleared: true))
        emulator.feed(ScreenInput.csi("22;2t") + ScreenInput.csi("23;2t"))
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
    }

    @Test func aTitleAfterAClearInTheSameTakeWins() {
        var emulator = Input.emulator(ScreenInput.csi("22t") + Input.bel("2;a"))
        _ = emulator.takeHostChanges()
        emulator.feed(ScreenInput.csi("23t") + Input.bel("2;b"))
        #expect(emulator.takeHostChanges() == TerminalHostChanges(title: "b"))
    }

    @Test func risEmptiesTheStackAndKeepsTheTitle() {
        let emulator = Input.emulator(
            Input.bel("2;a") + ScreenInput.csi("22t") + Input.bel("2;b") + ScreenInput.esc("c")
        )
        #expect(emulator.title == "b")
        #expect(emulator.screen.titleStack.isEmpty)
    }

    @Test func bellCountInHostChangesCountsSinceTheLastTake() {
        var emulator = Input.emulator(FixtureBytes.bel + FixtureBytes.bel)
        #expect(emulator.takeHostChanges().bellCount == 2)
        emulator.feed(FixtureBytes.bel)
        #expect(emulator.takeHostChanges().bellCount == 1)
        #expect(emulator.screen.bellCount == 3)
    }
}
