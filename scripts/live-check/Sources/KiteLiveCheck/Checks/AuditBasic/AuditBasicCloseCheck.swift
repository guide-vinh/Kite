import ApplicationServices
import Foundation
import LiveCheckCore

/// AB.close (AUDITBASIC, background mode): two follow-ups of AB.editor. (1) The Return key (key code 36) in the commit
/// field and in the editor, against "\r" typed with key code 0: which views take the real key. (2) Closing a project
/// window with a dirty editor tab and answering Don't Save: the copy keeps answering Accessibility (no hang); if it
/// stops, `sample` of the copy goes into the evidence.
struct AuditBasicCloseCheck: Check {
    let id = "AB.close"
    static let repo = "ab-ret"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = AuditBasicSupport(context: context)
        try await kit.makeRepo(
            Self.repo,
            files: ["code.txt": "    indented line\n", "Sample.swift": FixtureContents.sampleSwift]
        )
        try kit.write("    indented line\nchanged\n", to: "\(Self.repo)/code.txt")
        let driver = kit.driver
        var verdict = EditorVerdict()
        try await driver.openProject(Self.repo)
        try await returnKeys(kit, &verdict)
        try await swiftReturn(kit, &verdict)
        try await plainFolderReturn(kit, &verdict)
        try await closeDirty(kit, &verdict)
        return verdict.outcome
    }

    @MainActor
    private func returnKeys(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.showChanges(in: Self.repo)
        let field = try driver.requireCommitField(in: Self.repo)
        try driver.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: field)
        try await driver.gate.type("Summary")
        try await driver.gate.send(KeyStroke(.returnKey))
        try await driver.gate.type("body")
        try await kit.pause()
        let fieldText = field.valueText ?? ""
        verdict.note("commit field after Summary, Return (36), body: \(String(reflecting: fieldText))")
        kit.context.log("commit field after Summary, Return (36), body: \(String(reflecting: fieldText))")
        try await driver.clearCommitField(in: Self.repo)
        if let window = driver.projectWindow(Self.repo),
           let files = EditorAX.first(under: window, { $0.title == "Files" || $0.label == "Files" })
        {
            try driver.gate.press(files)
            try await kit.pause()
        }
        try await driver.openEditor("code.txt", in: Self.repo, expecting: "    indented line\nchanged\n")
        try driver.placeCaret(17, in: Self.repo)
        let before = try driver.text(in: Self.repo)
        try await driver.gate.send(KeyStroke(.returnKey))
        try await kit.pause()
        let afterKey = try driver.text(in: Self.repo)
        kit.context.log("editor after Return (36): \(String(reflecting: afterKey))")
        verdict.expect(
            afterKey != before,
            "Return (key code 36) in the editor inserts a line break (\(String(reflecting: afterKey)))"
        )
        try await driver.gate.type("\r")
        try await kit.pause()
        try verdict.note("after \\r typed (key code 0): \(String(reflecting: driver.text(in: Self.repo)))")
        kit.recordTexts(driver.projectWindow(Self.repo), "after the Return keys in the editor")
        await kit.shot("editor after the Return keys")
    }

    /// Return at the end of Sample.swift's line 6, first straight away, then after ⇧↓ ⇧→ → (AB.editor's order).
    @MainActor
    private func swiftReturn(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.openEditor("Sample.swift", in: Self.repo, expecting: FixtureContents.sampleSwift)
        for variant in ["straight", "after selection keys"] {
            let text = try driver.text(in: Self.repo)
            guard let line = EditorTextLines.range(ofLine: 5, in: text) else { return }
            if variant != "straight" {
                try driver.placeCaret(line.location + 8, in: Self.repo)
                try await driver.gate.send(KeyStroke(.downArrow, [.shift]))
                try await driver.gate.send(KeyStroke(.rightArrow, [.shift]))
                try await driver.gate.send(KeyStroke(.rightArrow))
                try await kit.pause()
            }
            try driver.placeCaret(line.location + line.length, in: Self.repo)
            try await driver.gate.send(KeyStroke(.returnKey))
            try await kit.pause()
            let after = try driver.text(in: Self.repo)
            kit.context.log("Sample.swift Return \(variant): length \(text.utf16.count) → \(after.utf16.count)")
            verdict.expect(after != text, "Return at the end of Sample.swift line 6 (\(variant)) inserts a line break")
        }
    }

    /// The same Return in a copy of Sample.swift inside ab-plainret, a folder that is not a git repository.
    @MainActor
    private func plainFolderReturn(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let folder = "ab-plainret"
        kit.remove(folder)
        try kit.write(FixtureContents.sampleSwift, to: "\(folder)/Sample.swift")
        try await driver.openProject(folder)
        try await driver.openEditor("Sample.swift", in: folder, expecting: FixtureContents.sampleSwift)
        let text = try driver.text(in: folder)
        guard let line = EditorTextLines.range(ofLine: 5, in: text) else { return }
        try driver.placeCaret(line.location + line.length, in: folder)
        try await driver.gate.send(KeyStroke(.returnKey))
        try await kit.pause()
        let after = try driver.text(in: folder)
        kit.context.log("non-repo Sample.swift Return: length \(text.utf16.count) → \(after.utf16.count)")
        verdict.expect(after != text, "Return in a folder that is not a repository inserts a line break")
        kit.recordTexts(driver.projectWindow(folder), "non-repo Return")
        try await driver.closeProject(folder)
    }

    @MainActor
    private func closeDirty(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let context = kit.context
        guard let window = driver.projectWindow(Self.repo), let close = window.element(kAXCloseButtonAttribute) else {
            verdict.expect(false, "close button of \(Self.repo)")
            return
        }
        try driver.gate.press(close)
        do {
            let answered = try await driver.answerIfAsked([EditorLabels.dontSave])
            verdict.note("question answered: \(answered ?? "none asked")")
        } catch {
            context.log("answering Don't Save: \(error.localizedDescription)")
            verdict.note("answering Don't Save: \(error.localizedDescription)")
        }
        var unresponsive = 0
        for second in 1 ... 12 {
            try await kit.pause(.seconds(1))
            let reading = context.app.childrenReading
            let windows = context.app.windows.map { $0.title ?? "?" }
            context
                .log(
                    "t+\(second)s: AX error \(reading.error.rawValue), windows \(windows), alive \(context.copyIsAlive)"
                )
            if reading.error != .success {
                unresponsive += 1
            }
        }
        verdict.expect(
            unresponsive == 0,
            "the copy answers Accessibility every second for 12 s after Don't Save (\(unresponsive) misses)"
        )
        verdict.expect(driver.projectWindow(Self.repo) == nil, "the project window is gone after Don't Save")
        if unresponsive > 0 {
            let result = try await context.tools.shell.run(context.tools.tool("sample"), [String(context.pid), "3"])
            context.log("sample: \(result.output.split(separator: "\n").suffix(3).joined(separator: " / "))")
        }
        await kit.shot("after Don't Save")
    }
}
