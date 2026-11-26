import Foundation
import LiveCheckCore
import Testing

/// `--engine` and `--checks terminal` (Supervisor, G1 engine flip).
struct ForcedEngineTests {
    let parser = CommandLineParser(catalog: CheckCatalog())
    let run = ["run", "--app", "/a/Kite.app", "--lock-owner", "o"]

    @Test func engineValuesMatchTheAppsSetting() {
        #expect(TerminalEngine.key == "terminal.engine")
        #expect(TerminalEngine.kite.storedJSON == V1Labels.kiteEngineJSON)
        #expect(TerminalEngine.kite.appValue == "kite")
        #expect(TerminalEngine.swiftTerm.appValue == "swiftTerm")
        #expect(TerminalEngine.kite.isKite && !TerminalEngine.swiftTerm.isKite)
    }

    @Test func engineIsWrittenAsJSONData() {
        let entry = TerminalEngine.kite.defaultsEntry
        #expect(entry.writeArguments(domain: "com.kite.app.agentcheck") == [
            "write", "com.kite.app.agentcheck", "terminal.engine", "-data", "226b69746522",
        ])
        #expect(TerminalEngine.swiftTerm.defaultsEntry.value == .data(Data("\"swiftTerm\"".utf8)))
    }

    @Test func readBackMatchesOnlyTheSameEngine() throws {
        let kite = try export(["terminal.engine": Data("\"kite\"".utf8)])
        let swift = try export(["terminal.engine": Data("\"swiftTerm\"".utf8)])
        let none = try export(["other": Data("1".utf8)])
        #expect(TerminalEngine.kite.isStored(in: kite))
        #expect(!TerminalEngine.kite.isStored(in: swift))
        #expect(TerminalEngine.swiftTerm.isStored(in: swift))
        #expect(!TerminalEngine.kite.isStored(in: none))
        #expect(!TerminalEngine.kite.isStored(in: TerminalPrefs(exported: Data())))
        #expect(TerminalEngine.storedText(in: none) == "nothing")
        #expect(TerminalEngine.storedText(in: swift) == "\"swiftTerm\"")
    }

    @Test func parsesEngineForRunAndDryRun() throws {
        #expect(try parser.parse(run + ["--engine", "kite"]).engine == .kite)
        #expect(try parser.parse(run + ["--engine", "swiftterm"]).engine == .swiftTerm)
        #expect(try parser.parse(run).engine == nil)
        #expect(try parser.parse(["dry-run", "--app", "a", "--engine", "kite"]).engine == .kite)
        #expect(throws: UsageError.badEngine("swiftTerm")) { try parser.parse(run + ["--engine", "swiftTerm"]) }
        #expect(throws: UsageError.badEngine("")) { try parser.parse(run + ["--engine", ""]) }
        #expect(throws: UsageError.unknownOption("--engine", .prepare)) {
            try parser.parse(["prepare", "--app", "a", "--engine", "kite"])
        }
        #expect(throws: UsageError.unknownOption("--engine", .explore)) {
            try parser.parse(["explore", "--app", "a", "--owner", "o", "--engine", "kite"])
        }
    }

    @Test func terminalRowsAreTheL2TermChecksAndTheTerminalLetters() {
        let catalog = CheckCatalog()
        let l2Term = catalog.ids.filter { $0.hasPrefix("L2.term.") }
        #expect(!l2Term.isEmpty)
        #expect(CheckCatalog.terminalRows == ["C", "D", "G", "H", "I", "L", "M", "N", "O"] + l2Term)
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

    private func export(_ values: [String: Data]) throws -> TerminalPrefs {
        try TerminalPrefs(exported: PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0))
    }
}
