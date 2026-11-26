import ApplicationServices
import Foundation
import LiveCheckCore

/// J — ⌘W while typing a commit message, project ahead with README.md changed on disk once it is open (fixture
/// only, put back afterwards). Drives: the Changes chip, the README.md row of the Changes list selected by AX (opens
/// its diff), a
/// click posted to the copy's PID in the middle of the commit message field (the real pointer does not move), typed
/// letters, File > Close by its key (⌘W). Asserts: the diff tab ("Diff text") is gone, the focused element is still
/// the commit message field, and letters typed afterwards land in it. The message is cleared again at the end.
struct EditorCommandWCheck: Check {
    let id = "J"
    static let change = "a changed line\n"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let fixtures = EditorFixtures(context: context)
        let project = FixtureContents.aheadRepo
        return try await driver.session([project], restore: fixtures.restoreAhead, cleanup: {
            if driver.commitField(in: project) != nil {
                try await driver.clearCommitField(in: project)
            }
        }) { verdict in
            try fixtures.write(EditorFixtures.aheadNotesText + Self.change, to: fixtures.aheadNotes)
            try await driver.showChanges(in: project)
            let listed = try await Waiter.until(timeout: EditorTiming.gitStatusWait) {
                (try? driver.row(named: FixtureContents.notesFile, in: project)) != nil // try?: absent until listed.
            }
            guard listed else { throw EditorCheckError.timedOut("README.md in the Changes list") }
            try await driver.select(row: FixtureContents.notesFile, in: project)
            let diffShown = try await Waiter.until(timeout: EditorTiming.fileOpenWait) { diff(driver, project) != nil }
            verdict.expect(diffShown, "README.md's diff opened (\(EditorLabels.diffText))")
            try await typeAndClose(driver, project, &verdict)
        }
    }

    private func diff(_ driver: EditorDriver, _ project: String) -> AXElement? {
        driver.projectWindow(project).flatMap { window in
            EditorAX.first(under: window) { $0.role == kAXTextAreaRole && $0.label == EditorLabels.diffText }
        }
    }

    private func fieldHasFocus(_ driver: EditorDriver) -> Bool {
        guard let focused = driver.app.focusedElement else { return false }
        return focused.role == kAXTextAreaRole && focused.label == EditorLabels.commitMessage
    }

    private func typeAndClose(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        let field = try driver.requireCommitField(in: project)
        guard let frame = EditorAX.frame(field) else { throw EditorCheckError.notFound("frame of the commit field") }
        try await driver.gate.click(at: EditorGeometry.center(frame))
        try await driver.gate.type("ab")
        let typed = try await Waiter
            .until(timeout: EditorTiming.uiWait) { driver.commitField(in: project)?.valueText == "ab" }
        verdict.expect(typed, "clicked into the commit message field and typed ab")
        let key = try await driver.pressKey(of: [EditorLabels.fileMenu, EditorLabels.close])
        let closed = try await Waiter.until(timeout: EditorTiming.uiWait) { diff(driver, project) == nil }
        verdict.expect(closed, "\(key) closed the diff tab (window \(driver.windowTitle(project)))")
        verdict.expect(fieldHasFocus(driver), "the commit message field kept the focus")
        try await driver.gate.type("cd")
        let continued = try await Waiter.until(timeout: EditorTiming.uiWait) {
            driver.commitField(in: project)?.valueText == "abcd"
        }
        let value = driver.commitField(in: project)?.valueText ?? "?"
        verdict.expect(continued, "typing went on in the field: \"\(value)\"")
        try await driver.screenshot("commit message after ⌘W")
    }
}
