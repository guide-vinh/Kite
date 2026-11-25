import Foundation
import LiveCheckCore

/// V — Multiple carets, in editor-sample/Sample.swift. Drives: the caret placed on line 2 by AX, ⌥-clicks posted to
/// the copy's PID at the start of lines 3 and 6 (frames from `AXBoundsForRange`; the real pointer does not move),
/// typed text, Undo, Escape, and Edit > Select Next Occurrence by its key in the current keymap (⌃G JetBrains, ⌥⌘E
/// classic). The extra carets themselves are not in Accessibility (AppKit's selection is the primary caret only), so
/// every assertion is on the text they produce: abc at all three line starts, one Undo removes all, after Escape a
/// typed x lands once, and after selecting value plus two next occurrences a typed VAL replaces three of them.
struct EditorMultiCaretCheck: Check {
    let id = "V"
    static let lines = [1, 2, 5]

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.editorSample
        return try await driver.session([project], restore: EditorFixtures(context: context).restoreEditorSample) {
            verdict in
            try await driver.openEditor(
                FixtureContents.sampleSwiftFile,
                in: project,
                expecting: FixtureContents.sampleSwift
            )
            try await threeCarets(driver, project, &verdict)
            try await escapeLeavesOne(driver, project, &verdict)
            try await nextOccurrences(driver, project, &verdict)
        }
    }

    private func threeCarets(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        let sample = FixtureContents.sampleSwift
        let starts = EditorTextLines.lineStarts(Self.lines, in: sample)
        guard starts.count == Self.lines.count, let first = starts.first else {
            throw EditorCheckError.notFound("the starts of lines \(Self.lines)")
        }
        try driver.placeCaret(first, in: project)
        for start in starts.dropFirst() {
            guard let frame = try driver.frame(of: NSRange(location: start, length: 1), in: project) else {
                throw EditorCheckError.notFound("frame of offset \(start)")
            }
            try await driver.gate.click(
                at: CGPoint(x: frame.minX + EditorLimits.frameTolerance, y: frame.midY),
                modifiers: [.option]
            )
            try await Waiter.pause(Timing.settleAfterInput)
        }
        let typed = try await driver.type("abc", in: project) { EditorTextLines.occurrences(of: "abc", in: $0) >= 3 }
        let text = try driver.text(in: project)
        verdict.expect(
            typed && EditorTextLines.linesBegin(Self.lines, with: "abc", in: text),
            "⌥-click at the start of lines \(Self.lines.map { $0 + 1 }) then abc: \(EditorTextLines.occurrences(of: "abc", in: text)) "
                + "copies, at those line starts: \(EditorTextLines.linesBegin(Self.lines, with: "abc", in: text))"
        )
        try await driver.screenshot("three carets after abc")
        try await driver.undo()
        let undone = try await driver.waitForText(in: project) { $0 == sample }
        verdict.expect(undone, "one Undo removed abc in all three places")
    }

    private func escapeLeavesOne(
        _ driver: EditorDriver,
        _ project: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        let sample = FixtureContents.sampleSwift
        try await driver.gate.send(KeyStroke(.escape))
        try await Waiter.pause(Timing.settleAfterInput)
        _ = try await driver.type("x", in: project) { $0 != sample }
        let text = try driver.text(in: project)
        let change = EditorTextChange.between(sample, text)
        verdict.expect(
            change?.inserted == "x" && change?.removed == "",
            "after Escape a typed x landed once "
                + "(inserted \"\(change?.inserted ?? "")\")"
        )
        let presses = try await driver.undoUntil(sample, in: project)
        verdict.expect(presses != nil, "Undo removed the x")
    }

    private func nextOccurrences(
        _ driver: EditorDriver,
        _ project: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        let sample = FixtureContents.sampleSwift
        guard let first = EditorTextLines.offset(of: "value", in: sample) else {
            throw EditorCheckError.notFound("value in the fixture")
        }
        try driver.placeCaret(first, length: "value".utf16.count, in: project)
        var key = ""
        for _ in 0 ..< EditorLimits.nextOccurrencePresses {
            key = try await driver.pressKey(of: [EditorLabels.editMenu, EditorLabels.selectNextOccurrence]).description
            try await Waiter.pause(Timing.settleAfterInput)
        }
        let wanted = EditorLimits.nextOccurrencePresses + 1
        _ = try await driver.type("VAL", in: project) { EditorTextLines.occurrences(of: "VAL", in: $0) >= wanted }
        let text = try driver.text(in: project)
        let replaced = EditorTextLines.occurrences(of: "VAL", in: text)
        let left = EditorTextLines.occurrences(of: "value", in: text)
        let total = EditorTextLines.occurrences(of: "value", in: sample)
        verdict.expect(
            replaced == wanted && left == total - wanted,
            "value selected, \(key) ×\(EditorLimits.nextOccurrencePresses), then VAL: \(replaced) replaced (want \(wanted)), "
                + "\(left) value left (want \(total - wanted))"
        )
        let presses = try await driver.undoUntil(sample, in: project)
        verdict.expect(presses != nil, "Undo brought back the fixture text")
    }
}
