import Foundation
import LiveCheckCore

/// SP.keys (SPLIT): editor-sample with Sample.swift and README.md open. ⌘\ splits (README.md to the right band),
/// ⌃⌘← and ⌃⌘→ give the left and right pane the keyboard (read from the window title, which names the focused pane's
/// tab), ⌘\ again joins. In `--mode background` the keys take the copy's command-channel routes (`splitEditorTab`,
/// `focusLeftEditorPane`, `focusRightEditorPane`). The window is captured after each step.
struct SplitKeysCheck: Check {
    let id = "SP.keys"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let editor = EditorDriver(context: context)
        let driver = SplitDriver(editor: editor)
        return try await editor.session(
            [SplitDriver.project], restore: EditorFixtures(context: context).restoreEditorSample,
            cleanup: { try await driver.join() }
        ) { verdict in
            let missing = try await driver.setUp()
            await driver.record("setup")
            guard verdict.expect(missing == nil, "setup: \(missing ?? "one band, both files") — \(driver.readout())")
            else { return }
            try await step(driver, SplitDriver.split, "⌘\\ splits: Sample.swift left, README.md right", &verdict) {
                driver.isSplit()
            }
            try await step(driver, SplitDriver.focusLeft, "⌃⌘← focuses the left pane (title Sample.swift)", &verdict) {
                driver.isSplit() && driver.titleNames(SplitDriver.left)
            }
            try await step(driver, SplitDriver.focusRight, "⌃⌘→ focuses the right pane (title README.md)", &verdict) {
                driver.isSplit() && driver.titleNames(SplitDriver.right)
            }
            try await step(driver, SplitDriver.split, "⌘\\ again joins: one band with both files", &verdict) {
                driver.isJoined()
            }
        }
    }

    /// Sends `stroke`, waits for `done`, records the fact with the readout and captures the window.
    private func step(
        _ driver: SplitDriver, _ stroke: KeyStroke, _ fact: String, _ verdict: inout EditorVerdict,
        done: @escaping @MainActor () -> Bool
    ) async throws {
        guard verdict.failed.isEmpty else { return }
        try await driver.send(stroke)
        let seen = try await driver.wait(done)
        await driver.record(fact)
        verdict.expect(seen, "\(fact) — \(driver.readout())")
    }
}
