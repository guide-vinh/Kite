@testable import TerminalCore

/// OSC byte builders for the round B tests (written from xterm `ctlseqs` and the OSC 8 spec).
enum OSCInput {
    /// `ESC ]` + `body` + BEL.
    static func bel(_ body: String) -> [UInt8] {
        FixtureBytes.osc + FixtureBytes.text(body) + FixtureBytes.bel
    }

    /// `ESC ]` + `body` + `ESC \`.
    static func st(_ body: String) -> [UInt8] {
        FixtureBytes.osc + FixtureBytes.text(body) + FixtureBytes.st
    }

    /// `ESC ]` + raw `payload` bytes + `ESC \`.
    static func raw(_ payload: [UInt8]) -> [UInt8] {
        FixtureBytes.osc + payload + FixtureBytes.st
    }

    /// A fresh emulator fed `input`.
    static func emulator(
        _ input: [UInt8],
        columns: Int = 20,
        rows: Int = 4,
        configuration: TerminalEmulatorConfiguration = TerminalEmulatorConfiguration()
    ) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: columns, rows: rows, configuration: configuration)
        emulator.feed(input)
        return emulator
    }
}
