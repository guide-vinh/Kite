import ApplicationServices
import Foundation
import LiveCheckCore

/// 43.2: in-sync with three terminal tabs ("+" twice), the first selected. A screenshot of the project window while it
/// is key, then Settings is opened (the copy stays frontmost; the project window is no longer key, so its
/// `controlActiveState` is inactive as with another app in front) and the project window is shot again by its
/// title. Asserted: three pills, one selected, and the project window not focused while the second shot was taken.
/// Whether the unselected titles stay readable is the catalog's manual part: the agent never makes the copy lose
/// focus to another app (Lead), and contrast is judged on the screenshots. Extra tabs and Settings are closed.
struct T43InactiveTitlesCheck: Check {
    let id = "43.2"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let strip = TerminalStrip(driver: t43.terminal)
        return try await t43.terminal.session(cleanup: {
            await t43.terminal.logging("closing Settings and the extra tabs") {
                try await t43.terminal.closeSettings()
                try await strip.closeExtraTabs()
            }
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.open(FixtureContents.inSyncRepo)
            while try t43.pills().count < Limits.t43TabCount {
                try await t43.terminal.newTab()
            }
            try await t43.select(0)
            let count = try t43.pills().count
            let selected = try t43.selectedIndex()
            verdict.require(
                count == Limits.t43TabCount && selected == 0, "three pills, the first selected",
                seen: "\(count) pills, selected \(selected.map { "\($0 + 1)" } ?? "none")"
            )
            let key = await context.screenshot(windowTitle: FixtureContents.inSyncRepo)
            let project = try t43.terminal.window()
            _ = try await t43.terminal.openSettings()
            let focused = context.app.element(kAXFocusedWindowAttribute)
            let notKey = focused.map { !CFEqual($0.raw, project.raw) } ?? false
            let inactive = await context.screenshot(windowTitle: FixtureContents.inSyncRepo)
            verdict.require(
                notKey, "the project window is not key while Settings is in front",
                seen: "focused window \(focused?.title ?? "none")"
            )
            verdict.note("screenshots: key \(key.url?.lastPathComponent ?? "missing"), not key "
                + "\(inactive.url?.lastPathComponent ?? "missing")")
        })
    }
}
