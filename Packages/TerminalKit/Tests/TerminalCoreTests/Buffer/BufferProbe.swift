@testable import TerminalCore

/// Helpers for buffer, selection and copy tests.
enum BufferProbe {
    /// An emulator of `columns` × `rows` fed `bytes`.
    static func emulator(
        columns: Int,
        rows: Int,
        lineCap: Int = 1000,
        byteCap: Int = TerminalLimits.maxScrollbackBytes,
        _ bytes: [UInt8] = []
    ) -> TerminalEmulator {
        var emulator = TerminalEmulator(
            columns: columns,
            rows: rows,
            scrollbackLineCap: lineCap,
            maxScrollbackBytes: byteCap,
            maxStyles: TerminalLimits.maxStyles
        )
        emulator.feed(bytes)
        return emulator
    }

    /// A reader over `emulator`'s screen.
    static func reader(_ emulator: TerminalEmulator) -> TerminalBufferReader {
        TerminalBufferReader(screen: emulator.screen)
    }

    /// The text of `line`: every cell's characters (wide tails skipped), trailing blanks trimmed.
    static func text(of line: TerminalBufferLine) -> String {
        var scalars = String.UnicodeScalarView()
        for column in 0 ..< line.columns {
            if case .wideTail = line.width(at: column) {
                continue
            }
            scalars.append(contentsOf: line.characters(at: column))
        }
        var text = String(scalars)
        while text.hasSuffix(" ") {
            text.removeLast()
        }
        return text
    }

    /// The absolute number of the first line whose text is `text`, or `nil`.
    static func number(of text: String, in reader: TerminalBufferReader) -> Int? {
        reader.lineRange.first { number in
            reader.line(number).map { Self.text(of: $0) } == text
        }
    }

    /// The texts of every line of `reader`, in order.
    static func lines(_ reader: TerminalBufferReader) -> [String] {
        reader.lineRange.compactMap { reader.line($0).map(text(of:)) }
    }
}
