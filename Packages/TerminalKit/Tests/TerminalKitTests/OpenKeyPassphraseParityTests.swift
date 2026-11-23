import AppKit
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// KX-PW: OpenKey-style Vietnamese-mode runs over ASCII keys (tone undo, đ/ư/ơ, back-to-back replacements, a
/// passphrase-like string) send the same bytes on the Kite engine and on SwiftTerm: Backspace is DEL, each synthetic
/// text is sent once as UTF-8, order is kept and nothing stays as marked text.
@MainActor
@Suite(.mainActorHeavy)
struct OpenKeyPassphraseParityTests {
    private static func openKeySteps(_ steps: [IMEStep]) -> [OpenKeyStep] {
        steps.map { step in
            switch step {
            case let .physical(text, keyCode): .physical(text, keyCode: keyCode)
            case let .synthetic(text): .synthetic(text)
            case let .backspace(count): .backspace(count)
            }
        }
    }

    @Test(arguments: OpenKeyPassphraseRuns.runs)
    func bothEnginesSendTheRunsBytes(run: OpenKeyPassphraseRuns.Run) throws {
        for (builder, swiftTermBuilder) in zip(IMEEventBuilder.allCases, KeyEventBuilder.allCases) {
            let kite = try GridInputHarness()
            try kite.play(run.steps, builder: builder)
            #expect(kite.bytes == run.bytes, "\(builder)")
            #expect(!kite.view.hasMarkedText(), "\(builder)")
            let swiftTerm = try TerminalInputHarness(mode: .legacy)
            try swiftTerm.play(Self.openKeySteps(run.steps), builder: swiftTermBuilder)
            #expect(swiftTerm.bytes == kite.bytes, "\(builder)")
        }
    }

    /// A line editor that erases one character per DEL (what a cooked-mode prompt with IUTF8 keeps) ends with
    /// `result`, which differs from what was typed: the Telex rules, not the terminal, changed the text.
    @Test(arguments: OpenKeyPassphraseRuns.runs)
    func theLineHoldsTheTelexResultNotTheTypedKeys(run: OpenKeyPassphraseRuns.Run) throws {
        let kite = try GridInputHarness()
        try kite.play(run.steps, builder: .appKit)
        var editor = LineEditorEcho()
        kite.feed(editor.consume(kite.bytes))
        let line = try GridMouseHarness.text(of: #require(kite.view.rows.first))
        #expect(line == run.result)
        #expect(run.result != run.typed)
    }
}
