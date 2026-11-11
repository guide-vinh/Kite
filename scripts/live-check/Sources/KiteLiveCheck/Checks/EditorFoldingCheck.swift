import CoreGraphics
import Foundation
import LiveCheckCore

/// W — Code folding, in editor-sample/Sample.swift. Drives: clicks posted to the copy's PID in the gutter's marker
/// column on the `func describe` line and on the "⋯" placeholder (frames from the "Line numbers" element and
/// `AXBoundsForRange`; the real pointer does not move), View > Fold All / Unfold All by their keys in the current
/// keymap, Edit > Find… by its key, typed "hidden" and Return. Asserts: the laid-out frame of the `let hidden` line
/// becomes empty when folded and normal again when opened (folds hide text in the layout only; `AXValue` keeps it).
/// The chevrons appear only while the real pointer hovers the gutter: needs a person.
struct EditorFoldingCheck: Check {
    let id = "W"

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
            let lines = try Lines(FixtureContents.sampleSwift)
            try driver.placeCaret(0, in: project)
            try await markerAndPlaceholder(driver, project, lines, &verdict)
            try await foldAll(driver, project, lines, &verdict)
            try await findOpens(driver, project, lines, &verdict)
            verdict.needsPerson("chevrons show while hovering the line-number column (needs the real mouse: hover)")
        }
    }

    /// The header line of the fold and a line inside it.
    struct Lines {
        let header: Int
        let inside: Int

        init(_ text: String) throws {
            guard let header = EditorTextLines.line(containing: "func describe", in: text),
                  let inside = EditorTextLines.line(containing: "let hidden", in: text)
            else { throw EditorCheckError.notFound("func describe / let hidden in the fixture") }
            self.header = header
            self.inside = inside
        }
    }

    /// `nil` when the line's frame cannot be read: then neither folded nor open is established.
    private func isFolded(_ driver: EditorDriver, _ project: String, _ lines: Lines) throws -> Bool? {
        try driver.lineFrame(lines.inside, in: project).map(EditorGeometry.isHidden)
    }

    private func waitFolded(_ driver: EditorDriver, _ project: String, _ lines: Lines, _ folded: Bool) async throws
        -> Bool
    {
        try await Waiter.until(timeout: EditorTiming.uiWait) { try isFolded(driver, project, lines) == folded }
    }

    private func frameText(_ driver: EditorDriver, _ project: String, _ lines: Lines) throws -> String {
        try driver.lineFrame(lines.inside, in: project).map(EditorGeometry.describe) ?? "no frame"
    }

    private func clickMarker(_ driver: EditorDriver, _ project: String, _ lines: Lines) async throws {
        guard let header = try driver.lineFrame(lines.header, in: project) else {
            throw EditorCheckError.notFound("frame of the func describe line")
        }
        let gutter = try driver.gutterFrame(in: project)
        try await driver.gate.click(at: EditorGeometry.foldMarkerPoint(gutter: gutter, line: header))
    }

    private func markerAndPlaceholder(
        _ driver: EditorDriver,
        _ project: String,
        _ lines: Lines,
        _ verdict: inout EditorVerdict
    ) async throws {
        verdict.expect(
            try isFolded(driver, project, lines) == false,
            try "let hidden laid out before folding: "
                + frameText(driver, project, lines)
        )
        try await clickMarker(driver, project, lines)
        let folded = try await waitFolded(driver, project, lines, true)
        verdict.expect(
            folded,
            try "click on the marker of func describe folded it (let hidden: "
                + "\(frameText(driver, project, lines)))"
        )
        try await driver.screenshot("func describe folded to ⋯")
        guard folded, let header = try driver.lineFrame(lines.header, in: project) else { return }
        // The placeholder is laid out right after the header line's last character.
        let point = CGPoint(x: header.maxX + EditorLimits.placeholderClickOffset, y: header.midY)
        try await driver.gate.click(at: point)
        await verdict.expect(try waitFolded(driver, project, lines, false), "click on ⋯ opened the fold")
    }

    private func foldAll(
        _ driver: EditorDriver,
        _ project: String,
        _ lines: Lines,
        _ verdict: inout EditorVerdict
    ) async throws {
        let fold = try await driver.pressKey(of: [EditorLabels.viewMenu, EditorLabels.foldAll])
        await verdict.expect(try waitFolded(driver, project, lines, true), "Fold All (\(fold)) folded func describe")
        let unfold = try await driver.pressKey(of: [EditorLabels.viewMenu, EditorLabels.unfoldAll])
        await verdict.expect(try waitFolded(driver, project, lines, false), "Unfold All (\(unfold)) opened it")
    }

    private func findOpens(
        _ driver: EditorDriver,
        _ project: String,
        _ lines: Lines,
        _ verdict: inout EditorVerdict
    ) async throws {
        try await clickMarker(driver, project, lines)
        guard try await waitFolded(driver, project, lines, true) else {
            verdict.expect(false, "folding func describe again by its marker")
            return
        }
        let find = try await driver.pressKey(of: [EditorLabels.editMenu, EditorLabels.find])
        try await Waiter.pause(Timing.settleAfterInput)
        try await driver.gate.type("hidden")
        try await driver.gate.send(KeyStroke(.returnKey))
        await verdict.expect(
            try waitFolded(driver, project, lines, false),
            "Find (\(find)) for hidden opened the fold by itself"
        )
        try await driver.gate.send(KeyStroke(.escape))
    }
}
