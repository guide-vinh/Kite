import ApplicationServices
import Foundation
import LiveCheckCore

/// L2.term.keys (FR-TERM-39, KX-03), in-sync on the Kite engine (its view is AX text). 400 numbered lines, then each
/// move twice: by its key (⌘PgUp ⌘PgDn ⌘Home ⌘End posted to the copy's PID with the fn flag) and by its View menu
/// item (AXPress). From the bottom: page up = the top row's number lower by rows − 1; page down = the bottom again;
/// top = line 1 in view with the prompt above it, and a further page up moves nothing; bottom = the bottom reading
/// again. The items show ⌘⇞ ⌘⇟ ⌘↖ ⌘↘ and are enabled with the terminal focused; while `less` holds the alternate
/// screen they are disabled and ⌘PgUp moves nothing (`+States`); with the editor focused they are disabled.
struct L2ScrollKeysCheck: Check {
    let id = "L2.term.keys"

    static let prefix = "L2K-"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = L2TermDriver(context: context)
        let evidence = L2TermEvidence(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.t43.finishClean()
            driver.t43.removeFixture(L2Fixtures.root)
        }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            try await driver.workspace.run(L2TermDriver.numbered(Self.prefix, Limits.l2ScrollLines))
            let bottom = try await driver.waitForView(Self.prefix, timeout: Timing.l2OutputWait) {
                $0.shows(Limits.l2ScrollLines)
            }
            verdict.require(bottom.shows(Limits.l2ScrollLines), "the last line is in view", seen: bottom.summary)
            guard bottom.shows(Limits.l2ScrollLines) else { return }
            itemsAreReady(driver, &verdict)
            try await moves("key", driver, evidence, bottom: bottom, &verdict) { try await driver.press($0) }
            try await moves("menu", driver, evidence, bottom: bottom, &verdict) { try await driver.choose($0) }
            try await alternateScreen(driver, evidence, &verdict)
            try await editorFocused(driver, evidence, &verdict)
        })
    }

    /// With the terminal focused each item is enabled and shows its key.
    private func itemsAreReady(_ driver: L2TermDriver, _ verdict: inout TerminalVerdict) {
        for move in L2TermDriver.Move.allCases {
            let item = driver.item(move)
            let shortcut = item.flatMap(driver.shortcut(of:))
            verdict.require(
                item?.isEnabled == true && shortcut == move.shortcutText,
                "View > \(move.itemTitle) is enabled with \(move.shortcutText)",
                seen: driver.describeItem(move)
            )
        }
    }

    /// Page up, page down, top (then page up again), bottom, each by `act`, judged on the view's numbers.
    private func moves(
        _ route: String,
        _ driver: L2TermDriver,
        _ evidence: L2TermEvidence,
        bottom: L2ScrollView,
        _ verdict: inout TerminalVerdict,
        act: (L2TermDriver.Move) async throws -> Void
    ) async throws {
        try await act(.pageUp)
        let up = try await driver.waitForView(Self.prefix) { bottom.isOnePage(below: $0) }
        verdict.require(
            bottom.isOnePage(below: up),
            "\(route): page up moves one screen less one line",
            seen: up.summary
        )
        try await act(.pageDown)
        let down = try await driver.waitForView(Self.prefix) { $0 == bottom }
        verdict.require(down == bottom, "\(route): page down returns to the bottom", seen: down.summary)
        try await act(.top)
        let top = try await driver.waitForView(Self.prefix) { $0.isAtTop(first: 1) }
        verdict.require(top.isAtTop(first: 1), "\(route): top shows the oldest line", seen: top.summary)
        let topText = await evidence.record("\(route) at the top", [
            "bottom: \(bottom.summary)", "page up: \(up.summary)", "page down: \(down.summary)", "top: \(top.summary)",
            "text:", driver.workspace.terminalText,
        ])
        verdict.note(topText)
        try await act(.pageUp)
        try await Waiter.pause(Timing.l2ScrollWait)
        let clamped = driver.view(Self.prefix)
        verdict.require(clamped == top, "\(route): page up at the top moves nothing", seen: clamped.summary)
        try await act(.bottom)
        let live = try await driver.waitForView(Self.prefix) { $0 == bottom }
        verdict.require(live == bottom, "\(route): bottom returns to live", seen: live.summary)
    }
}
