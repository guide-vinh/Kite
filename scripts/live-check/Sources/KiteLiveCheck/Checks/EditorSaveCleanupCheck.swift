import Foundation
import LiveCheckCore

/// X — Clean up on save, in editor-sample. Drives: Settings > Editor (both On save switches on by AXPress), the caret
/// at a line end by AX, typed spaces, File > Save by its key, Undo. Asserts on the files on disk: Sample.swift loses
/// the spaces and ends with a newline, README.md keeps them and ends with a newline, nothing else changed; and on the
/// editor text: one Undo after the Swift save brings back the text as typed (spaces, no final newline). Afterwards
/// the switches go back to what they were and the fixture files are rewritten.
struct EditorSaveCleanupCheck: Check {
    let id = "X"
    static let spaces = "   "
    static let switches = [EditorLabels.trimTrailingWhitespace, EditorLabels.finalNewline]

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let fixtures = EditorFixtures(context: context)
        let project = FixtureContents.editorSample
        let settings = EditorSettings(driver: driver)
        var before: [String: Bool] = [:]
        return try await driver.session([project], restore: fixtures.restoreEditorSample, cleanup: {
            try await settings.open(tab: EditorLabels.settingsTabEditor)
            for (label, wasOn) in before {
                try await settings.set(label, on: wasOn)
            }
            try await settings.close()
        }) { verdict in
            try await settings.open(tab: EditorLabels.settingsTabEditor)
            for label in Self.switches {
                before[label] = try await settings.set(label, on: true)
            }
            try await settings.close()
            try await swiftFile(driver, fixtures, project, &verdict)
            try await markdownFile(driver, fixtures, project, &verdict)
        }
    }

    /// Types the spaces at the end of line `line`, saves, and returns the text as typed and the file as saved.
    private func addSpacesAndSave(
        _ driver: EditorDriver,
        _ url: URL,
        _ original: String,
        line: Int,
        _ project: String
    ) async throws -> (typed: String, saved: String) {
        guard let range = EditorTextLines.range(ofLine: line, in: original) else {
            throw EditorCheckError.notFound("line \(line + 1) of \(url.lastPathComponent)")
        }
        try driver.placeCaret(range.location + range.length, in: project)
        _ = try await driver.type(Self.spaces, in: project) { $0 != original }
        let typed = try driver.text(in: project)
        try await driver.pressKey(of: [EditorLabels.fileMenu, EditorLabels.save])
        let fixtures = EditorFixtures(context: driver.context)
        _ = try await Waiter.until(timeout: EditorTiming.saveWait) { try fixtures.read(url) != original }
        return try (typed, fixtures.read(url))
    }

    private func swiftFile(
        _ driver: EditorDriver,
        _ fixtures: EditorFixtures,
        _ project: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        let original = FixtureContents.sampleSwift
        try await driver.openEditor(FixtureContents.sampleSwiftFile, in: project, expecting: original)
        let (typed, saved) = try await addSpacesAndSave(driver, fixtures.sampleSwift, original, line: 1, project)
        verdict.expect(EditorSaveCleanup.lineIsTrimmed(saved, line: 1), "Sample.swift line 2 saved without the spaces")
        verdict.expect(EditorSaveCleanup.endsWithNewline(saved), "Sample.swift saved with a final newline")
        verdict.expect(
            EditorSaveCleanup.bodyMatches(saved, expectedBody: original),
            "Sample.swift otherwise unchanged on disk"
        )
        try await driver.undo()
        let undone = try await driver.waitForText(in: project) { $0 == typed }
        verdict.expect(undone, "one Undo after saving brought back the spaces and the missing final newline")
        try await driver.closeActiveTab()
    }

    private func markdownFile(
        _ driver: EditorDriver,
        _ fixtures: EditorFixtures,
        _ project: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        let original = FixtureContents.readme
        guard let line = EditorTextLines.line(containing: "A small page", in: original) else {
            throw EditorCheckError.notFound("the text line of README.md")
        }
        try await driver.openEditor(FixtureContents.readmeFile, in: project, expecting: original)
        let (typed, saved) = try await addSpacesAndSave(driver, fixtures.readme, original, line: line, project)
        verdict.expect(
            EditorSaveCleanup.lineKeepsSpaces(saved, line: line, spaces: Self.spaces.count),
            "README.md line \(line + 1) saved with its spaces"
        )
        verdict.expect(EditorSaveCleanup.endsWithNewline(saved), "README.md saved with a final newline")
        verdict.expect(EditorSaveCleanup.bodyMatches(saved, expectedBody: typed), "README.md otherwise as typed")
        try await driver.closeActiveTab()
    }
}
