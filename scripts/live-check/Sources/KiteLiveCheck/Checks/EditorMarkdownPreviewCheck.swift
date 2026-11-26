import ApplicationServices
import Foundation
import LiveCheckCore

/// Y — Markdown preview, editor-sample/README.md. Drives: View > Markdown Preview by its key (⇧⌘V), typed text with
/// the caret placed by AX, AXPress on the preview's links, Cancel on the browser question by AXPress. Asserts: the
/// "Markdown preview" group appears and its menu item is checked, the Stripes image is shown and the remote image
/// says "(image not loaded)", typed text shows in the preview while the editor keeps focus, the relative link opens
/// docs/guide.md in a tab, the web link asks first and Cancel leaves the copy frontmost. The web link is pressed
/// only after the relative link proved that link presses reach the preview's own handler.
struct EditorMarkdownPreviewCheck: Check {
    let id = "Y"
    static let menu = [EditorLabels.viewMenu, EditorLabels.markdownPreview]
    static let typed = " Fresh words"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.editorSample
        return try await driver.session([project], restore: EditorFixtures(context: context).restoreEditorSample) {
            verdict in
            try await driver.openEditor(FixtureContents.readmeFile, in: project, expecting: FixtureContents.readme)
            try driver.placeCaret(0, in: project)
            let key = try await driver.pressKey(of: Self.menu)
            let shown = try await Waiter.until(timeout: EditorTiming.uiWait) { preview(driver, project) != nil }
            let checked = try driver.isChecked(Self.menu)
            verdict.expect(shown && checked, "\(key) showed the Markdown preview (menu item checked: \(checked))")
            guard shown else { return }
            images(driver, project, &verdict)
            try await typing(driver, project, &verdict)
            if try await relativeLink(driver, project, &verdict) {
                try await webLink(driver, project, &verdict)
            } else {
                verdict.needsPerson("web link not pressed: the relative link did not open through the preview")
            }
        }
    }

    func preview(_ driver: EditorDriver, _ project: String) -> AXElement? {
        driver.projectWindow(project).flatMap { EditorAX.named(EditorLabels.markdownPreviewGroup, under: $0) }
    }

    private func images(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) {
        let group = preview(driver, project)
        let stripes = group.flatMap { EditorAX.named("Stripes", roles: [kAXImageRole], under: $0) }
        verdict.expect(stripes != nil, "the Stripes image is shown (AXImage \"Stripes\")")
        let remote = "Build status " + EditorLabels.imageNotLoadedSuffix
        let mark = group.flatMap { EditorAX.named(remote, under: $0) }
        verdict.expect(mark != nil, "the remote image shows \"\(remote)\"")
    }

    private func typing(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        let original = FixtureContents.readme
        guard let line = EditorTextLines.line(containing: "A small page", in: original),
              let range = EditorTextLines.range(ofLine: line, in: original)
        else { throw EditorCheckError.notFound("the text line of README.md") }
        try driver.placeCaret(range.location + range.length, in: project)
        _ = try await driver.type(Self.typed, in: project) { $0.contains(Self.typed) }
        let updated = try await Waiter.until(timeout: EditorTiming.uiWait) {
            guard let group = preview(driver, project) else { return false }
            return EditorAX.first(under: group) { element in
                EditorAX.names(element).contains { $0.contains(Self.typed.trimmingCharacters(in: .whitespaces)) }
            } != nil
        }
        verdict.expect(updated, "typing \"\(Self.typed)\" showed in the preview")
        verdict.expect(driver.editorHasFocus(in: project), "the editor kept the focus while typing")
        let presses = try await driver.undoUntil(original, in: project)
        verdict.expect(presses != nil, "Undo brought back the fixture text")
    }

    private func link(_ name: String, _ driver: EditorDriver, _ project: String) -> AXElement? {
        preview(driver, project).flatMap { EditorAX.named(name, roles: [EditorAX.linkRole], under: $0) }
    }

    /// Presses Guide; `true` when docs/guide.md opened in a tab of the project.
    private func relativeLink(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws
        -> Bool
    {
        guard let guide = link("Guide", driver, project) else {
            verdict.expect(false, "the Guide link is in the preview (AXLink \"Guide\")")
            return false
        }
        try driver.gate.press(guide)
        let title = EditorLabels.windowTitle(file: FixtureContents.guideFile, project: project)
        let opened = try await Waiter.until(timeout: EditorTiming.fileOpenWait) { driver.windowTitle(project) == title }
        verdict.expect(
            opened,
            "the Guide link opened \(FixtureContents.guideFile) (title \(driver.windowTitle(project)))"
        )
        guard opened else { return false }
        try driver.gate.pressMenuItem([EditorLabels.windowMenu, EditorLabels.previousTab])
        let readme = EditorLabels.windowTitle(file: FixtureContents.readmeFile, project: project)
        _ = try await Waiter.until(timeout: EditorTiming.uiWait) { driver.windowTitle(project) == readme }
        return preview(driver, project) != nil
    }

    private func webLink(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        guard let website = link("Website", driver, project) else {
            verdict.expect(false, "the Website link is in the preview (AXLink \"Website\")")
            return
        }
        try driver.gate.press(website)
        let asked = try await Waiter.until(timeout: EditorTiming.uiWait) { question(driver) != nil }
        verdict.expect(asked, "the Website link asked first (\(question(driver) ?? "no question"))")
        try await driver.screenshot("browser question")
        let cancelled = try driver.answer([EditorLabels.cancel]) != nil
        let gone = try await Waiter.until(timeout: EditorTiming.uiWait) { question(driver) == nil }
        verdict.expect(cancelled && gone, "Cancel closed the question")
        let front = driver.gate.frontmostBundleID ?? "unknown"
        verdict.expect(driver.context.identity.isCopy(bundleID: front), "no browser came up: frontmost is \(front)")
    }

    /// The text of the browser question ("Open example.com in your browser?"), if one is shown.
    private func question(_ driver: EditorDriver) -> String? {
        for window in driver.app.windows {
            let text = EditorAX.first(under: window) { element in
                EditorAX.names(element).contains {
                    $0.hasPrefix(EditorLabels.webLinkQuestionPrefix) && $0.hasSuffix(EditorLabels.webLinkQuestionSuffix)
                }
            }
            if let text {
                return EditorAX.names(text).first
            }
        }
        return nil
    }
}
