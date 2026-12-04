import Foundation
import LiveCheckCore
import Testing

/// `--checks terminal` (Supervisor, G1 engine flip), and `--engine` gone with the engine switch (TE-MIG-05).
struct TerminalRowsTests {
    let parser = CommandLineParser(catalog: CheckCatalog())
    let run = ["run", "--app", "/a/Kite.app", "--lock-owner", "o"]

    @Test func engineIsNoLongerAnOption() {
        #expect(throws: UsageError.unknownOption("--engine", .run)) { try parser.parse(run + ["--engine", "kite"]) }
        #expect(throws: UsageError.unknownOption("--engine", .dryRun)) {
            try parser.parse(["dry-run", "--app", "a", "--engine", "kite"])
        }
    }

    @Test func terminalRowsAreTheL2TermChecksAndTheTerminalLetters() {
        let catalog = CheckCatalog()
        let l2Term = catalog.ids.filter { $0.hasPrefix("L2.term.") }
        #expect(!l2Term.isEmpty)
        #expect(CheckCatalog.terminalRows == ["C", "D", "H", "I", "L", "M", "N", "O"] + l2Term)
        #expect(catalog.selection(CheckCatalog.terminalRows).unknown.isEmpty)
        #expect(Set(CheckCatalog.terminalRows).count == CheckCatalog.terminalRows.count)
    }

    @Test func checksTerminalSelectsExactlyTheTerminalRows() throws {
        let command = try parser.parse(run + ["--checks", "terminal"])
        #expect(command.checks == CheckCatalog.terminalRows)
        let ids = CheckCatalog().selection(command.checks ?? []).checks.map(\.id)
        #expect(ids == CheckCatalog.terminalRows)
        let mixed = try parser.parse(run + ["--checks", "A,terminal,C,43.1"])
        #expect(mixed.checks == ["A"] + CheckCatalog.terminalRows + ["43.1"])
        #expect(CheckCatalog.expandingGroups(["B", "C"]) == ["B", "C"])
    }
}
