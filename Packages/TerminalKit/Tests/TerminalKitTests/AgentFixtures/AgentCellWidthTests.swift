import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X1b, A5: the cells each engine gives the text agents print, against the width the agent assumes
/// (`AgentTextSample.agentWidth`). A mismatch shifts every box border after the text. Measured as the cursor column
/// after the text is printed from column 0. Mismatches on today's code are known issues (`AgentKnownIssues`).
@MainActor
struct AgentCellWidthTests {
    private nonisolated static let pairs = AgentEngineKind.allCases.flatMap { kind in
        AgentTextFixture.samples.map { (kind, $0) }
    }

    @Test(arguments: pairs)
    func textTakesTheCellsTheAgentAssumes(kind: AgentEngineKind, sample: AgentTextSample) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(sample.text)
        let width = engine.cursor.column
        AgentReport.line(
            "cell-width",
            ["engine": kind.rawValue, "sample": sample.name],
            ["cells": Double(width), "agent": Double(sample.agentWidth)]
        )
        withKnownIssue("\(kind) \(sample.name): \(width) cells, agent assumes \(sample.agentWidth)") {
            #expect(width == sample.agentWidth)
        } when: {
            AgentKnownIssues.widths.contains(AgentKnownIssues.Key(kind, sample.name))
        }
    }

    /// Vietnamese in NFD (macOS file names): each base letter and its marks share one cell, and the cells read back
    /// as the NFC letters.
    @Test(arguments: AgentEngineKind.allCases)
    func decomposedVietnameseCombinesIntoOneCellPerLetter(kind: AgentEngineKind) throws {
        let engine = try AgentEngines.make(kind)
        engine.output(AgentTextFixture.vietnamese.decomposedStringWithCanonicalMapping)
        let letters = AgentTextFixture.vietnamese.map(String.init)
        let cells = engine.cells(row: 0).prefix(letters.count).map(\.precomposedStringWithCanonicalMapping)
        #expect(Array(cells) == letters, "\(kind): \(cells)")
    }
}
