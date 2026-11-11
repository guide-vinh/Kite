import Foundation
import LiveCheckCore

/// S — Brackets, in editor-sample/Sample.swift. Drives: AX caret placement (`AXSelectedTextRange`) on the "Editor"
/// text area and typed key events. Asserts from the editor's `AXValue` and caret: `foo(` becomes `foo()` with the
/// caret between, `)` steps over, `(` inside the string literal stays single, Undo gets back to the fixture text.
/// The bracket frames are drawing only: needs a person (screenshot taken with the caret after `)`).
struct EditorBracketsCheck: Check {
    let id = "S"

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
            try await steps(driver, project, &verdict)
        }
    }

    private func steps(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        let sample = FixtureContents.sampleSwift
        guard let blank = EditorTextLines.firstBlankLine(in: sample),
              let start = EditorTextLines.range(ofLine: blank, in: sample)?.location
        else { throw EditorCheckError.notFound("an empty line in the fixture") }
        try driver.placeCaret(start, in: project)
        _ = try await driver.type("foo(", in: project) { $0.contains("foo(") }
        let opened = try driver.text(in: project)
        let inserted = EditorTextChange.between(sample, opened)?.inserted ?? ""
        verdict.expect(inserted == "foo()", "typing foo( on line \(blank + 1) inserted \"\(inserted)\" (want foo())")
        let between = try driver.caret(in: project)
        verdict.expect(
            between?.location == start + 4 && between?.length == 0,
            "caret after foo( at \(between.map { "\($0.location)+\($0.length)" } ?? "?") (want \(start + 4)+0)"
        )
        try await driver.gate.type(")")
        _ = try await Waiter
            .until(timeout: EditorTiming.uiWait) { try driver.caret(in: project)?.location == start + 5 }
        let closed = try driver.text(in: project)
        let extra = EditorTextChange.between(opened, closed).map { "\"\($0.inserted)\" inserted" } ?? "text unchanged"
        verdict.expect(closed == opened, "typing ) stepped over the auto-closed bracket: \(extra)")
        verdict.expect(
            try driver.caret(in: project)?.location == start + 5,
            try "caret after ) at \(driver.caret(in: project)?.location ?? -1) (want \(start + 5))"
        )
        try await insideString(driver, project, closed, &verdict)
        try driver.placeCaret(start + 5, in: project)
        try await driver.screenshot("caret after the ) of foo()")
        verdict.needsPerson("both brackets of foo() get a frame with the caret after ) (drawing, not observable by AX)")
        let presses = try await driver.undoUntil(sample, in: project)
        verdict.expect(
            presses != nil,
            "Undo brought back the fixture text after \(presses.map(String.init) ?? "no") presses"
        )
    }

    /// `(` typed before the closing `)` of "value (in a string)": a closed pair would insert "()".
    private func insideString(
        _ driver: EditorDriver,
        _ project: String,
        _ before: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        let marker = "a string)"
        guard let found = EditorTextLines.offset(of: marker, in: before) else {
            throw EditorCheckError.notFound("\(marker) in the editor text")
        }
        try driver.placeCaret(found + "a string".utf16.count, in: project)
        _ = try await driver.type("(", in: project) { $0 != before }
        let after = try driver.text(in: project)
        let inserted = EditorTextChange.between(before, after)?.inserted ?? ""
        verdict.expect(inserted == "(", "typing ( inside the string literal inserted \"\(inserted)\" (want a single ()")
    }
}
