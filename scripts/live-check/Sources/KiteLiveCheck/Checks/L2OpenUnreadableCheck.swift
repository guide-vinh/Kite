import Foundation
import LiveCheckCore

/// L2.sfo.unreadable (FR-PRJ-11 acceptance 6): `lc2/sfo/notes` open; `lc2/sfo/loose/locked.txt` made unreadable
/// (`chmod 000` by `FileManager`, a fixture file only; readable again in the cleanup in every case) and handed over by
/// path. Pass: the project window shows "The file “<path, ~-abbreviated>” could not be read.", no editor tab opens and
/// the title stays "notes"; the banner's Dismiss (AXPress) removes it.
struct L2OpenUnreadableCheck: Check {
    let id = "L2.sfo.unreadable"

    static let unreadable: Int = 0o000
    static let readable: Int = 0o644

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2FileDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        let locked = driver.file(L2Fixtures.looseFolder, L2Fixtures.lockedFile)
        return try await driver.terminal.session(cleanup: {
            await driver.terminal.logging("making locked.txt readable") { try permissions(locked, Self.readable) }
            await driver.finish()
        }, { verdict in
            try await driver.makeFixtures()
            let notes = TerminalDriver.name(of: L2Fixtures.notesProject)
            try await driver.terminal.open(L2Fixtures.notesProject)
            try permissions(locked, Self.unreadable)
            try await context.openWithCopy([locked])
            let message = L2Labels.unreadable(shownPath: L2Labels.displayPath(locked.path))
            let shown = try await Waiter.until(timeout: Timing.l2FileOpenWait) { bannerShows(driver, message) }
            verdict.require(shown, "the window's banner says the file could not be read", seen: bannerTexts(driver))
            let tabs = driver.editorTabs(among: [L2Fixtures.lockedFile])
            verdict.require(tabs.isEmpty, "no editor tab opens", seen: tabs.isEmpty ? "none" : tabs.joined())
            verdict.require(driver.title == notes, "the title stays the project's", seen: driver.title)
            await verdict.note(evidence.record("banner", driver.state([L2Fixtures.lockedFile]) + [
                "expected banner: \(message)", "banner texts: \(bannerTexts(driver))",
            ]))
            guard shown, let window = driver.terminal.workspace.frontWindow,
                  let dismiss = TerminalAX.button(L2Labels.dismiss, under: window) else { return }
            try context.gate.press(dismiss)
            let gone = try await Waiter.until(timeout: Timing.terminalUIWait) { !bannerShows(driver, message) }
            verdict.require(gone, "Dismiss removes the banner", seen: gone ? "gone" : "still shown")
        })
    }

    private func permissions(_ url: URL, _ mode: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: mode)], ofItemAtPath: url.path)
    }

    @MainActor
    private func bannerShows(_ driver: L2FileDriver, _ message: String) -> Bool {
        guard let window = driver.terminal.workspace.frontWindow else { return false }
        return TerminalAX.texts(under: window).contains { $0.contains(message) }
    }

    @MainActor
    private func bannerTexts(_ driver: L2FileDriver) -> String {
        guard let window = driver.terminal.workspace.frontWindow else { return "no project window" }
        let texts = TerminalAX.texts(under: window).filter { $0.contains(L2Labels.readFailure) }
        return texts.isEmpty ? "no \"\(L2Labels.readFailure)\" text" : texts.joined(separator: " | ")
    }
}
