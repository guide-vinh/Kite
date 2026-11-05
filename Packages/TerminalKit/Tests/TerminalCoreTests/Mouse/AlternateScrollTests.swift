import TerminalCore
import Testing

/// `AlternateScroll` (brief T11 A5, TE-IN-08): when the wheel sends cursor keys, and which bytes.
struct AlternateScrollTests {
    private static let upNormal: [UInt8] = [0x1B, 0x5B, 0x41] // ESC [ A
    private static let downNormal: [UInt8] = [0x1B, 0x5B, 0x42] // ESC [ B
    private static let upApplication: [UInt8] = [0x1B, 0x4F, 0x41] // ESC O A
    private static let downApplication: [UInt8] = [0x1B, 0x4F, 0x42] // ESC O B

    @Test func activeOnlyOnTheAlternateScreenWith1007AndNoTracking() {
        var modes = TerminalModes()
        #expect(modes.alternateScroll)
        #expect(AlternateScroll.isActive(modes: modes, isAlternateScreen: true))
        #expect(!AlternateScroll.isActive(modes: modes, isAlternateScreen: false))
        modes.mouseTracking = .normal
        #expect(!AlternateScroll.isActive(modes: modes, isAlternateScreen: true))
        modes.mouseTracking = .off
        modes.alternateScroll = false
        #expect(!AlternateScroll.isActive(modes: modes, isAlternateScreen: true))
    }

    @Test func modeSequencesDriveIt() {
        var emulator = TerminalEmulator(columns: 10, rows: 3)
        emulator.feed(ScreenInput.csi("?1049h"))
        #expect(AlternateScroll.isActive(modes: emulator.screen.modes, isAlternateScreen: true))
        emulator.feed(ScreenInput.csi("?1007l"))
        #expect(!AlternateScroll.isActive(modes: emulator.screen.modes, isAlternateScreen: true))
    }

    @Test func linesBecomeCursorKeysInNormalMode() {
        let modes = TerminalModes()
        #expect(AlternateScroll.encode(lines: 3, modes: modes) == Self.upNormal + Self.upNormal + Self.upNormal)
        #expect(AlternateScroll.encode(lines: -2, modes: modes) == Self.downNormal + Self.downNormal)
        #expect(AlternateScroll.encode(lines: 0, modes: modes) == [])
    }

    @Test func applicationCursorKeysUseSS3() {
        var modes = TerminalModes()
        modes.applicationCursorKeys = true
        #expect(AlternateScroll.encode(lines: 1, modes: modes) == Self.upApplication)
        #expect(AlternateScroll.encode(lines: -2, modes: modes) == Self.downApplication + Self.downApplication)
    }

    @Test func pressesAreCappedPerCall() {
        let cap = TerminalLimits.maxAlternateScrollLines
        #expect(cap == 64)
        let modes = TerminalModes()
        #expect(AlternateScroll.encode(lines: cap, modes: modes).count == cap * 3)
        #expect(AlternateScroll.encode(lines: cap + 1, modes: modes).count == cap * 3)
        #expect(AlternateScroll.encode(lines: -10000, modes: modes) == Array(repeating: Self.downNormal, count: cap)
            .flatMap(\.self))
        #expect(AlternateScroll.encode(lines: Int.min, modes: modes).count == cap * 3)
    }
}
