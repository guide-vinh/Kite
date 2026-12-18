import CoreGraphics
import Foundation
import LiveCheckCore

/// LF.curline — one current-line band. In editor-sample/Sample.swift the caret is put on five lines in turn by AX
/// (`AXSelectedTextRange`), each drawn before the next, then moved two lines down by ↓ (command channel); then another
/// tab and back. After each part the window screenshot is sampled right of every short line's text
/// (`CurrentLineBands`): exactly the caret's line differs from the background.
struct LiveFreeCurrentLineCheck: Check {
    let id = "LF.curline"
    private static let placedLines = 0 ... 4
    private static let arrowPresses = 2
    private static let sampledLines = 0 ... 8

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.editorSample
        return try await driver.session([project], restore: EditorFixtures(context: context).restoreEditorSample) {
            verdict in
            let sample = FixtureContents.sampleSwift
            try await driver.openEditor(FixtureContents.sampleSwiftFile, in: project, expecting: sample)
            for line in Self.placedLines {
                guard let start = EditorTextLines.range(ofLine: line, in: sample)?.location else {
                    throw EditorCheckError.notFound("line \(line + 1) of the fixture")
                }
                try driver.placeCaret(start, in: project)
                try await Waiter.pause(EditorTiming.drawSettle)
            }
            for _ in 0 ..< Self.arrowPresses {
                try await driver.gate.send(KeyStroke(.downArrow))
                try await Waiter.pause(EditorTiming.drawSettle)
            }
            let caretLine = Self.placedLines.upperBound + Self.arrowPresses
            let want = EditorTextLines.range(ofLine: caretLine, in: sample)?.location
            verdict.expect(
                try driver.caret(in: project)?.location == want,
                "caret at the start of line \(caretLine + 1)"
            )
            try await expectOneBand(driver, project, caretLine, "after 5 placements and 2 ↓", &verdict)
            try await driver.openFile(FixtureContents.readmeFile, in: project)
            try await driver.openFile(FixtureContents.sampleSwiftFile, in: project)
            try await expectOneBand(driver, project, caretLine, "after README.md and back", &verdict)
        }
    }

    private func expectOneBand(
        _ driver: EditorDriver,
        _ project: String,
        _ caretLine: Int,
        _ what: String,
        _ verdict: inout EditorVerdict
    ) async throws {
        // Not `EditorDriver.screenshot`: it drops a capture with any note, and in background mode a covered window
        // always carries one; only a blank capture is unusable here.
        try await Waiter.pause(EditorTiming.drawSettle)
        let shot = await driver.context.screenshot()
        driver.context.log("screenshot (\(what)): \(shot.url?.path ?? "none") \(shot.note ?? "")")
        guard let url = shot.url, let image = try? PNGCodec.read(url), !PixelUniformity.isBlankOrUniform(image) else {
            verdict.expect(false, "\(what): no usable screenshot")
            return
        }
        let editor = try EditorAX.frame(driver.requireEditor(in: project))
        guard let editor, let window = try EditorAX.frame(driver.requireWindow(project)) else {
            throw EditorCheckError.notFound("editor and window frames of \(project)")
        }
        driver.context
            .log("\(what): editor \(EditorGeometry.describe(editor)), window \(EditorGeometry.describe(window))")
        var samples: [Int: [UInt8]] = [:]
        for line in Self.sampledLines {
            guard let frame = try driver.lineFrame(line, in: project), frame.height > 0 else { continue }
            let point = CurrentLineBands.point(line: frame, editor: editor, window: window)
            driver.context.log("line \(line + 1): \(EditorGeometry.describe(frame)), sample at \(point)")
            guard frame.maxX < point.x, let color = CurrentLineBands.color(at: point, window: window, in: image)
            else { continue }
            samples[line] = color
        }
        let banded = CurrentLineBands.banded(samples)
        driver.context
            .log("\(what): sampled lines \(samples.keys.sorted().map { $0 + 1 }), banded \(banded.map { $0 + 1 })")
        verdict.expect(samples.count >= Self.placedLines.count, "\(what): \(samples.count) lines sampled")
        verdict.expect(
            banded == [caretLine],
            "\(what): band on lines \(banded.map { $0 + 1 }) (want only \(caretLine + 1))"
        )
    }
}
