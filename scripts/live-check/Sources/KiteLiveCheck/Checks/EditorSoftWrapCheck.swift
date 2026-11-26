import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// T — Soft wrap, in editor-sample/Sample.swift. Drives: View > Soft Wrap (AXPress on the menu item), README.md as a
/// second tab, Window > Show Previous Tab, Settings > Editor. Asserts: the menu checkmark, the long line's laid-out
/// frame (`AXBoundsForRange`) taller than one line and right of the line-number column and inside the editor's
/// scroll area, the choice kept after switching tabs (and README.md's own tab unwrapped), the Settings default switch
/// present. Turns Soft Wrap off again.
struct EditorSoftWrapCheck: Check {
    let id = "T"
    static let menu = [EditorLabels.viewMenu, EditorLabels.softWrap]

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
            try driver.placeCaret(0, in: project)
            try await wrap(driver, project, &verdict)
            try await switchTabs(driver, project, &verdict)
            try driver.gate.pressMenuItem(Self.menu)
            await verdict.expect(try driver.waitForCheck(Self.menu, false), "View > Soft Wrap turned off again")
            try await settingsDefault(driver, &verdict)
        }
    }

    private func wrap(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        let sample = FixtureContents.sampleSwift
        guard let long = EditorTextLines.line(containing: "func longLine", in: sample),
              let short = try driver.lineFrame(1, in: project)
        else { throw EditorCheckError.notFound("the frames of the sample's lines") }
        let unwrapped = try driver.lineFrame(long, in: project)
        verdict.expect(try !(driver.isChecked(Self.menu)), "View > Soft Wrap unchecked before")
        try driver.gate.pressMenuItem(Self.menu)
        await verdict.expect(try driver.waitForCheck(Self.menu, true), "View > Soft Wrap checked after pressing it")
        _ = try await Waiter.until(timeout: EditorTiming.uiWait) {
            guard let frame = try driver.lineFrame(long, in: project) else { return false }
            return EditorGeometry.isWrapped(frame, singleLineHeight: short.height)
        }
        try await layoutFacts(driver, project, line: long, lineHeight: short.height, before: unwrapped, &verdict)
        try await driver.screenshot("Sample.swift wrapped")
    }

    private func layoutFacts(
        _ driver: EditorDriver,
        _ project: String,
        line: Int,
        lineHeight: CGFloat,
        before: CGRect?,
        _ verdict: inout EditorVerdict
    ) async throws {
        guard let frame = try driver.lineFrame(line, in: project) else {
            throw EditorCheckError.notFound("frame of the longLine line")
        }
        let shown = EditorGeometry.describe(frame)
        verdict.expect(
            EditorGeometry.isWrapped(frame, singleLineHeight: lineHeight),
            "longLine wrapped: \(shown), one line is \(Int(lineHeight)) pt (before: \(before.map(EditorGeometry.describe) ?? "?"))"
        )
        let gutter = try driver.gutterFrame(in: project)
        verdict.expect(
            EditorGeometry.isRight(of: gutter.maxX, frame),
            "no wrapped text under the line-number column (gutter right edge \(Int(gutter.maxX)))"
        )
        let editor = try driver.requireEditor(in: project)
        let scroll = driver.ancestor(of: editor, role: EditorAX.scrollAreaRole).flatMap(EditorAX.frame)
        verdict.expect(
            scroll.map { frame.maxX <= $0.maxX + EditorLimits.frameTolerance } ?? false,
            "wrapped line inside the editor's scroll area (\(scroll.map(EditorGeometry.describe) ?? "no scroll area"))"
        )
    }

    private func switchTabs(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        try await driver.openEditor(FixtureContents.readmeFile, in: project, expecting: FixtureContents.readme)
        verdict.expect(try !(driver.isChecked(Self.menu)), "README.md's own tab: Soft Wrap unchecked (per tab)")
        try driver.gate.pressMenuItem([EditorLabels.windowMenu, EditorLabels.previousTab])
        let sampleTitle = EditorLabels.windowTitle(file: FixtureContents.sampleSwiftFile, project: project)
        let back = try await Waiter.until(timeout: EditorTiming.uiWait) { driver.windowTitle(project) == sampleTitle }
        verdict.expect(back, "Show Previous Tab went back to Sample.swift (title \(driver.windowTitle(project)))")
        await verdict.expect(try driver.waitForCheck(Self.menu, true), "Soft Wrap still checked on Sample.swift")
    }

    private func settingsDefault(_ driver: EditorDriver, _ verdict: inout EditorVerdict) async throws {
        let settings = EditorSettings(driver: driver)
        try await settings.open(tab: EditorLabels.settingsTabEditor)
        let on = try settings.isOn(EditorLabels.softWrapDefault)
        verdict.expect(true, "Settings > Editor has \"\(EditorLabels.softWrapDefault)\" (now \(on ? "on" : "off"))")
        try await settings.close()
    }
}
