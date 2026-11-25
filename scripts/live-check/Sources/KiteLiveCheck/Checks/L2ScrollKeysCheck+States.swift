import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.term.keys, the disabled states: `less +G lc2/pager.txt` (the alternate screen, at the file's end, so a PgUp that
/// reached less would move its page; quit with `q`) and the editor focused (README.md opened from the tree, the
/// "Editor" text area focused by `AXFocused`).
extension L2ScrollKeysCheck {
    static let pagerQuit = "q"

    /// Writes the numbered pager file and returns the `less +G '<path>'` command for it.
    func pagerCommand(_ driver: L2TermDriver) throws -> String {
        let url = driver.context.fixture(L2Fixtures.pagerFile)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(L2Fixtures.pagerText.utf8).write(to: url)
        return "less +G '\(url.path)'"
    }

    func alternateScreen(
        _ driver: L2TermDriver, _ evidence: L2TermEvidence, _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.workspace.run(pagerCommand(driver))
        let entered = try await Waiter.until(timeout: Timing.l2AlternateScreenWait) {
            let view = driver.view(Self.prefix)
            return view.shownNumbers.isEmpty && driver.view(L2Fixtures.pagerPrefix).shows(Limits.l2PagerLines)
        }
        verdict.require(entered, "less took the alternate screen", seen: driver.view(Self.prefix).summary)
        guard entered else { return }
        let before = driver.workspace.terminalText
        allDisabled("while less shows the alternate screen", driver, help: L2Labels.needsMainScreen, &verdict)
        try await driver.press(.pageUp)
        try await Waiter.pause(Timing.l2ScrollWait)
        let after = driver.workspace.terminalText
        verdict.require(
            after == before,
            "⌘PgUp moves nothing on the alternate screen",
            seen: "text unchanged \(after == before)"
        )
        let note = await evidence.record(
            "alternate screen",
            L2TermDriver.Move.allCases.map(driver.describeItem)
                + ["text:", after]
        )
        verdict.note(note)
        try await driver.context.gate.type(Self.pagerQuit)
        let left = try await Waiter.until(timeout: Timing.l2AlternateScreenWait) {
            !driver.view(Self.prefix).shownNumbers.isEmpty
        }
        verdict.require(left, "q leaves less (the main screen is back)", seen: driver.view(Self.prefix).summary)
    }

    func editorFocused(
        _ driver: L2TermDriver, _ evidence: L2TermEvidence, _ verdict: inout TerminalVerdict
    ) async throws {
        try await driver.terminal.openFromTree(FixtureContents.readmeFile)
        let window = try driver.terminal.window()
        guard let editor = AXSearch.first(
            AXQuery(role: kAXTextAreaRole, label: EditorLabels.editorTextArea), under: window
        ) else { throw V1CheckError.notFound("the \"\(EditorLabels.editorTextArea)\" text area") }
        try driver.context.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: editor)
        let focused = try await Waiter.until(timeout: Timing.defaultWait) {
            driver.context.app.focusedElement.map { CFEqual($0.raw, editor.raw) } ?? false
        }
        verdict.require(focused, "the editor has the keyboard", seen: "editor focused \(focused)")
        guard focused else { return }
        allDisabled("with the editor focused", driver, help: L2Labels.needsTerminalFocus, &verdict)
        let note = await evidence.record("editor focused", L2TermDriver.Move.allCases.map(driver.describeItem))
        verdict.note(note)
    }

    /// Every item is disabled; its help (when AX exposes it on the menu item) is reported, not judged.
    private func allDisabled(
        _ moment: String, _ driver: L2TermDriver, help: String, _ verdict: inout TerminalVerdict
    ) {
        for move in L2TermDriver.Move.allCases {
            let item = driver.item(move)
            verdict.require(
                item?.isEnabled == false,
                "View > \(move.itemTitle) is disabled \(moment)",
                seen: driver.describeItem(move)
            )
        }
        let helps = L2TermDriver.Move.allCases.compactMap { driver.item($0)?.help }
        verdict.note("items' help \(moment): \(helps.isEmpty ? "not exposed" : helps.joined(separator: " / ")) "
            + "(expected \"\(help)\")")
    }
}
