@testable import TerminalCore
import Testing

/// Bounded reflow fuzzing (brief T13 "Fuzz invariants"): generated shell-like output on a random size, then random
/// resizes. The default scrollback cap (10 000 lines) is never reached by these inputs, which the tests check, so no
/// line is dropped. A failure names the seed and index so it can be replayed. The long run (`LongFuzzTests`) calls
/// the same per-index checks.
struct ReflowFuzzTests {
    private typealias Config = ReflowFuzzConfiguration

    /// Structure after every resize of a sequence (widths and heights both change).
    @Test(arguments: Config.inputRanges)
    func resizesKeepTheScreenStructure(indices: Range<Int>) {
        Self.expectNoViolation(in: indices, Self.structureViolation(index:))
    }

    /// The logical text (lines joined, padding removed, trailing blanks trimmed, styles and links as values) and the
    /// cursor's logical position are the same after every resize.
    @Test(arguments: Config.inputRanges)
    func resizesPreserveTheLogicalTextAndCursor(indices: Range<Int>) {
        Self.expectNoViolation(in: indices, Self.textViolation(index:))
    }

    /// Width W → w → W, narrow-first and widen-first. The state is first reflowed once (W → w0 → W): trailing
    /// blanks that spilled onto a row of their own past a wrap are trimmed by reflow (brief item 4), so only a
    /// reflowed state can come back row for row; the raw output is covered by `resizesPreserveTheLogicalTextAndCursor`.
    /// A full screen (fix round 2) restores the scrollback and the normal grid line for line, and the cursor exactly.
    /// For a screen that is not full, no resize from a not-full state moves a scrollback line onto the screen.
    @Test(arguments: Config.inputRanges)
    func roundTripRestoresTheRows(indices: Range<Int>) {
        Self.expectNoViolation(in: indices, Self.roundTripViolation(index:))
    }

    private static func expectNoViolation(in indices: Range<Int>, _ check: (Int) -> String?) {
        for index in indices {
            if let violation = check(index) {
                Issue.record(Comment(rawValue: violation))
                return
            }
        }
    }

    /// Structure input `index`: its first violation, or `nil`.
    static func structureViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: Config.structureSeed, index: index)
        var generator = ReflowContentGenerator(seed: seed)
        var emulator = emulator(&generator)
        for step in 0 ..< generator.int(Config.resizeCounts) {
            emulator.resize(columns: generator.int(Config.columns), rows: generator.int(Config.rows))
            if let violation = ReflowFuzzInvariants.structureViolation(in: emulator.screen) {
                return "seed \(seed) index \(index) resize \(step): \(violation)"
            }
        }
        return nil
    }

    /// Text input `index`: its first violation, or `nil`.
    static func textViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: Config.textSeed, index: index)
        var generator = ReflowContentGenerator(seed: seed)
        var emulator = emulator(&generator)
        let expected = (
            ReflowStream.logicalLines(of: emulator.screen),
            ReflowStream.cursorPosition(of: emulator.screen)
        )
        for step in 0 ..< generator.int(Config.resizeCounts) {
            emulator.resize(columns: generator.int(Config.columns), rows: generator.int(Config.rows))
            let violation = capViolation(emulator)
                ?? ReflowFuzzInvariants.textViolation(in: emulator.screen, expected: expected)
            if let violation {
                return "seed \(seed) index \(index) resize \(step): \(violation)"
            }
        }
        return nil
    }

    /// Round-trip input `index`: its first violation, or `nil`.
    static func roundTripViolation(index: Int) -> String? {
        let seed = FuzzConfiguration.seed(base: Config.roundTripSeed, index: index)
        var generator = ReflowContentGenerator(seed: seed)
        var original = emulator(&generator)
        let size = (columns: original.screen.columns, rows: original.screen.rows)
        let first = generator.int(Config.columns)
        // The first width must differ, or the resize does nothing and the state is not reflowed.
        original.resize(columns: first == size.columns ? Config.columns.upperBound + 1 : first, rows: size.rows)
        original.resize(columns: size.columns, rows: size.rows)
        let isFull = ReflowFuzzInvariants.isScreenFull(original.screen)
        let narrow = size.columns > Config.columns.lowerBound
            ? generator.int(Config.columns.lowerBound ... size.columns - 1) : nil
        let wide = generator.int(size.columns + 1 ... Config.columns.upperBound + 1)
        for width in [narrow, wide].compactMap(\.self) {
            let violation = isFull
                ? roundTripViolation(original, through: width)
                : pullBackViolation(original, through: width)
            if let violation {
                return "seed \(seed) index \(index) via \(width) (full: \(isFull)): \(violation)"
            }
        }
        return nil
    }

    /// `original` resized to `width` and back must equal `original`.
    private static func roundTripViolation(_ original: TerminalEmulator, through width: Int) -> String? {
        var emulator = original
        emulator.resize(columns: width, rows: original.screen.rows)
        emulator.resize(columns: original.screen.columns, rows: original.screen.rows)
        let isRestored = ReflowStream.lines(of: emulator.screen) == ReflowStream.lines(of: original.screen)
            && emulator.screen.cursor == original.screen.cursor
            && emulator.screen.isWrapPending == original.screen.isWrapPending
            && emulator.scrollbackCount == original.scrollbackCount
        return capViolation(emulator) ?? (isRestored ? nil : "rows or cursor not restored")
    }

    /// Resizes `original` to `width` and back; each resize from a screen that is not full must keep every logical
    /// line that was wholly in the scrollback there.
    private static func pullBackViolation(_ original: TerminalEmulator, through width: Int) -> String? {
        var emulator = original
        for columns in [width, original.screen.columns] {
            let isFull = ReflowFuzzInvariants.isScreenFull(emulator.screen)
            let before = ReflowFuzzInvariants.completeScrollbackLines(of: emulator.screen)
            emulator.resize(columns: columns, rows: original.screen.rows)
            if let violation = capViolation(emulator) {
                return violation
            }
            if !isFull, ReflowFuzzInvariants.completeScrollbackLines(of: emulator.screen) < before {
                return "a scrollback line came back onto the screen at width \(columns)"
            }
        }
        return nil
    }

    /// A random size fed one generated input.
    private static func emulator(_ generator: inout ReflowContentGenerator) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: generator.int(Config.columns), rows: generator.int(Config.rows))
        emulator.feed(generator.makeBytes())
        return emulator
    }

    private static func capViolation(_ emulator: TerminalEmulator) -> String? {
        emulator.scrollbackCount < emulator.screen.scrollbackLineCap ? nil : "scrollback cap reached; the input is too long"
    }
}
