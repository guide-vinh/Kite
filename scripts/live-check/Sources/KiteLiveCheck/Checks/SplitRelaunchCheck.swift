import Foundation
import LiveCheckCore

/// SP.relaunch (SPLIT): editor-sample with Sample.swift and README.md open, split by ⌘\ (README.md right). The copy
/// quits the harness's usual way (`CheckContext.quitCopy`, Terminate answered if asked) and is launched again: the
/// project window comes back with the same two bands. If the copy does not reopen the window by itself, the project is
/// opened again (logged) and the bands are judged then. The clean-up joins the panes, so later checks start unsplit.
struct SplitRelaunchCheck: Check {
    let id = "SP.relaunch"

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
            try await driver.send(SplitDriver.split)
            let split = try await driver.wait { driver.isSplit() }
            await driver.record("split before the quit")
            guard verdict.expect(split, "⌘\\ splits before the quit — \(driver.readout())") else { return }
            try await quitAndRelaunch(driver)
            let restored = try await driver.wait { driver.isSplit() }
            await driver.record("after the relaunch")
            verdict.expect(restored, "after the relaunch: Sample.swift left, README.md right — \(driver.readout())")
        }
    }

    private func quitAndRelaunch(_ driver: SplitDriver) async throws {
        let editor = driver.editor
        let watcher = Task { @MainActor in
            _ = try await Waiter.until(timeout: Timing.terminateWait) {
                try editor.answer([EditorLabels.terminate]) != nil
            }
        }
        defer { watcher.cancel() }
        try await driver.context.quitCopy()
        try await driver.context.relaunch()
        let shown = try await Waiter.until(timeout: EditorTiming.projectOpenWait) {
            editor.projectWindow(SplitDriver.project) != nil
        }
        driver.context.log("after the relaunch the copy \(shown ? "reopened" : "did not reopen") the project window")
        if !shown {
            try await editor.openProject(SplitDriver.project)
        }
    }
}
