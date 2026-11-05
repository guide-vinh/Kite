@testable import TerminalCore

/// Feeds bytes and collects the replies (brief T7). Every query here is written by us from xterm `ctlseqs` and the
/// VT510 manual.
enum ReplyProbe {
    static let esc = "\u{1B}"

    /// `ESC [` + `body`.
    static func csi(_ body: String) -> [UInt8] {
        ScreenInput.csi(body)
    }

    /// `ESC P` + `body` + `ESC \`.
    static func dcs(_ body: String) -> [UInt8] {
        FixtureBytes.dcs + FixtureBytes.text(body) + FixtureBytes.st
    }

    /// The bytes of `text` with `^[` standing for ESC, so expected replies read like the specs.
    static func bytes(_ text: String) -> [UInt8] {
        Array(text.replacingOccurrences(of: "^[", with: esc).utf8)
    }

    /// The replies `input` produces on a fresh `columns` × `rows` emulator with `configuration`.
    static func replies(
        to input: [UInt8],
        columns: Int = 20,
        rows: Int = 6,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration()
    ) -> [UInt8] {
        var emulator = TerminalEmulator(columns: columns, rows: rows, configuration: configuration)
        emulator.feed(input)
        return emulator.takeReplies()
    }

    /// The replies `input` produces when fed one byte at a time.
    static func repliesByteAtATime(to input: [UInt8], configuration: TerminalEmulatorConfiguration) -> [UInt8] {
        var emulator = TerminalEmulator(columns: 20, rows: 6, configuration: configuration)
        for byte in input {
            emulator.feed([byte])
        }
        return emulator.takeReplies()
    }

    /// The replies `input` produces when fed in two parts split at `offset`.
    static func replies(to input: [UInt8], splitAt offset: Int, configuration: TerminalEmulatorConfiguration)
        -> [UInt8]
    {
        var emulator = TerminalEmulator(columns: 20, rows: 6, configuration: configuration)
        emulator.feed(input[..<offset])
        emulator.feed(input[offset...])
        return emulator.takeReplies()
    }

    /// True when `needle` occurs in `haystack` as a contiguous run.
    static func contains(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        guard !needle.isEmpty, needle.count <= haystack.count else {
            return needle.isEmpty
        }
        return (0 ... haystack.count - needle.count).contains { start in
            haystack[start ..< start + needle.count].elementsEqual(needle)
        }
    }
}
