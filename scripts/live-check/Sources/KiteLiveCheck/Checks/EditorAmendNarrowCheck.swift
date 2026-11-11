import CoreGraphics
import Foundation
import LiveCheckCore

/// F — Amend in a narrow window, project ahead. Drives: Settings > Appearance > Text size Extra Large (AXPress on the
/// segment), the window's `AXSize` set below any minimum (the copy clamps it: the narrowest it allows; no mouse
/// drag), the Changes chip, the Amend toggle and the card's Amend button by AXPress. Asserts: the field fills with the
/// last commit's message, and the laid-out frame of its first line (`AXBoundsForRange`) lies inside the field's
/// visible area, which lies inside the window. Afterwards Amend is turned off, the window size and text size go back.
struct EditorAmendNarrowCheck: Check {
    let id = "F"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.aheadRepo
        let settings = EditorSettings(driver: driver)
        var textSize: String?
        var frame: CGRect?
        return try await driver.session([project], restore: {}, cleanup: {
            try await putBack(driver, settings, project, textSize: textSize, frame: frame)
        }) { verdict in
            frame = driver.projectWindow(project).flatMap(EditorAX.frame)
            try await settings.open(tab: EditorLabels.settingsTabAppearance)
            textSize = try await settings.choose(EditorLabels.extraLarge, in: EditorLabels.textSize)
            try await settings.close()
            guard let start = frame else { throw EditorCheckError.notFound("frame of the \(project) window") }
            let narrow = CGSize(width: EditorLimits.narrowestWindowWidth, height: start.height)
            let clamped = try await driver.resizeWindow(project, to: narrow)
            verdict.expect(
                (clamped?.width ?? start.width) < start.width,
                "window made narrowest: \(EditorGeometry.describe(start)) → \(clamped.map(EditorGeometry.describe) ?? "?")"
            )
            try await driver.showChanges(in: project)
            try await amend(driver, project, &verdict)
        }
    }

    private func amend(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        guard let toggle = driver.amendToggle(in: project) else {
            throw EditorCheckError.notFound("the Amend toggle of \(project)")
        }
        try driver.gate.press(toggle)
        let asked = try await Waiter
            .until(timeout: EditorTiming.uiWait) { driver.amendConfirmButton(in: project) != nil }
        guard asked, let confirm = driver.amendConfirmButton(in: project) else {
            throw EditorCheckError.timedOut("the card \"\(EditorLabels.amendQuestion)\"")
        }
        try driver.gate.press(confirm)
        let message = FixtureContents.aheadCommit
        let filled = try await Waiter.until(timeout: EditorTiming.uiWait) {
            driver.commitField(in: project)?.valueText?.hasPrefix(message) ?? false
        }
        verdict.expect(filled, "Amend filled the field with the last commit's message")
        try await driver.screenshot("amend in the narrowest window, Extra Large")
        try firstLineFits(driver, project, message, &verdict)
    }

    private func firstLineFits(
        _ driver: EditorDriver,
        _ project: String,
        _ message: String,
        _ verdict: inout EditorVerdict
    ) throws {
        let field = try driver.requireCommitField(in: project)
        let visibleArea = driver.ancestor(of: field, role: EditorAX.scrollAreaRole) ?? field
        guard let line = EditorAX.bounds(of: NSRange(location: 0, length: message.utf16.count), in: field),
              let visible = EditorAX.frame(visibleArea),
              let window = driver.projectWindow(project).flatMap(EditorAX.frame)
        else { throw EditorCheckError.notFound("frames of the commit message field") }
        verdict.expect(
            EditorGeometry.contains(visible, line),
            "first line \(EditorGeometry.describe(line)) inside the field \(EditorGeometry.describe(visible))"
        )
        verdict.expect(
            EditorGeometry.contains(window, visible),
            "field inside the window \(EditorGeometry.describe(window))"
        )
    }

    /// Amend off (the draft goes back), window size and text size as before, whatever step the check reached.
    private func putBack(
        _ driver: EditorDriver,
        _ settings: EditorSettings,
        _ project: String,
        textSize: String?,
        frame: CGRect?
    ) async throws {
        if driver.projectWindow(project) != nil, let toggle = driver.amendToggle(in: project), toggle.valueText == "1" {
            try driver.gate.press(toggle)
            _ = try await Waiter
                .until(timeout: EditorTiming.uiWait) { driver.amendToggle(in: project)?.valueText == "0" }
        }
        if let frame, driver.projectWindow(project) != nil {
            _ = try await driver.resizeWindow(project, to: frame.size)
        }
        if let textSize {
            try await settings.open(tab: EditorLabels.settingsTabAppearance)
            try await settings.choose(textSize, in: EditorLabels.textSize)
            try await settings.close()
        }
    }
}
