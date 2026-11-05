@testable import TerminalCore
import Testing

/// Round B1 of brief T17: `TerminalEmulator.feed` takes the buffer path, which prints runs of printable ASCII through
/// `TerminalScreen.printASCII` (`VTParser+ASCII`, `TerminalScreen+PrintASCII`). The general path is the parser's
/// action-by-action `feed(_:into:)` applied with `TerminalScreen.apply`, as before round B1. For seeded random inputs
/// (`FastPathInputGenerator`) the fast path must leave exactly the same screen — cells, cluster tables, styles,
/// widths, wrap marks, cursor, scrollback, print state, counters — and report the same changes (dirty rows,
/// scrolled lines) after every chunk, whether the bytes are split in two at every offset or come in random chunks.
struct FastPathDifferentialTests {
    enum Constants {
        static let seed: UInt64 = 0xB1FA_57A5_C11D_0001
        static let inputCount = 32
        /// Small grids reach wrapping, wide-character cuts and scrolling quickly.
        static let sizes: [(columns: Int, rows: Int)] = [(10, 4), (1, 1), (2, 3), (13, 5), (7, 2), (40, 6)]
        static let scrollbackLineCap = 6
        static let scrollbackByteCap = 2000
        /// A small style table, so compaction and dropped styles happen during the input.
        static let maxStyles = 6
        static let maxHyperlinks = 2
        static let maxChunk = 7
    }

    @Test func fastPathMatchesTheGeneralPathAtEverySplit() {
        for index in 0 ..< Constants.inputCount {
            let size = Constants.sizes[index % Constants.sizes.count]
            var generator = FastPathInputGenerator(seed: Constants.seed &+ UInt64(index), columns: size.columns)
            let input = generator.makeInput()
            for split in 0 ... input.count {
                let label = "input \(index) size \(size.columns)x\(size.rows) split \(split)"
                guard Self.compare(input, chunks: [0 ..< split, split ..< input.count], size: size, label: label) else {
                    return
                }
            }
        }
    }

    @Test func fastPathMatchesTheGeneralPathInRandomChunks() {
        for index in 0 ..< Constants.inputCount {
            let size = Constants.sizes[index % Constants.sizes.count]
            let seed = Constants.seed &+ UInt64(index)
            var generator = FastPathInputGenerator(seed: seed, columns: size.columns)
            let input = generator.makeInput()
            var random = SplitMix64(seed: ~seed)
            var chunks: [Range<Int>] = []
            while (chunks.last?.upperBound ?? 0) < input.count {
                let start = chunks.last?.upperBound ?? 0
                chunks.append(start ..< min(start + 1 + Int(random.next() % UInt64(Constants.maxChunk)), input.count))
            }
            guard Self.compare(input, chunks: chunks, size: size, label: "input \(index) in chunks") else {
                return
            }
        }
    }

    /// A sequence without contiguous storage goes action by action (the general path) inside the emulator too.
    @Test func nonContiguousInputMatchesTheGeneralPath() {
        let size = Constants.sizes[0]
        var generator = FastPathInputGenerator(seed: Constants.seed, columns: size.columns)
        let input = generator.makeInput()
        var reference = GeneralPathTerminal(screen: Self.emulator(columns: size.columns, rows: size.rows).screen)
        reference.feed(input[...])
        var emulator = Self.emulator(columns: size.columns, rows: size.rows)
        emulator.feed(input.lazy.map(\.self))
        #expect(ScreenState(of: emulator.screen) == ScreenState(of: reference.screen))
    }

    /// ASCII over wide characters (cutting a pair at both ends), at the last column with autowrap off, after a ZWJ,
    /// in DEC Special Graphics and in insert mode.
    @Test func asciiRunsAtTheEdgeCases() {
        let input = ScreenInput.text("中文字ab中") + ScreenInput.csi("1;2H") + ScreenInput.text("xyz")
            + ScreenInput.csi("?7l") + ScreenInput.csi("2;3H") + ScreenInput.text("0123456789abcdef")
            + ScreenInput.csi("?7h") + ScreenInput.text("👍\u{200D}ghijklmnopqrstuvwxyz") + ScreenInput.crlf
            + ScreenInput.esc("(0") + ScreenInput.text("lqqk") + ScreenInput.esc("(B") + ScreenInput.csi("4h")
            + ScreenInput.csi("1;1H") + ScreenInput.text("ins") + ScreenInput.csi("4l")
        let size = (columns: 5, rows: 3)
        #expect(Self.compare(input, chunks: [0 ..< input.count], size: size, label: "edge cases"))
    }

    /// Feeds `input` in `chunks` to the emulator (fast path) and to the general path; after every chunk compares the
    /// whole state, then takes the changes from both. Records an issue and returns false at the first difference.
    private static func compare(
        _ input: [UInt8],
        chunks: [Range<Int>],
        size: (columns: Int, rows: Int),
        label: String
    ) -> Bool {
        var emulator = emulator(columns: size.columns, rows: size.rows)
        var reference = GeneralPathTerminal(screen: emulator.screen)
        for (number, chunk) in chunks.enumerated() {
            emulator.feed(input[chunk])
            reference.feed(input[chunk])
            let actual = ScreenState(of: emulator.screen)
            let expected = ScreenState(of: reference.screen)
            guard actual == expected else {
                Issue.record("\(label), after chunk \(number): \(actual.diff(expected))")
                return false
            }
            _ = emulator.takeChanges()
            _ = reference.screen.takeChanges()
        }
        return true
    }

    private static func emulator(columns: Int, rows: Int) -> TerminalEmulator {
        TerminalEmulator(
            columns: columns,
            rows: rows,
            scrollbackLineCap: Constants.scrollbackLineCap,
            maxScrollbackBytes: Constants.scrollbackByteCap,
            maxStyles: Constants.maxStyles,
            maxHyperlinks: Constants.maxHyperlinks
        )
    }
}

/// The general path: a parser handing every action, prints as `.printRun`s, to `TerminalScreen.apply`.
private struct GeneralPathTerminal {
    var screen: TerminalScreen
    var parser = VTParser()

    mutating func feed(_ bytes: ArraySlice<UInt8>) {
        var screen = screen
        parser.feed(bytes) { screen.apply($0) }
        self.screen = screen
    }
}
