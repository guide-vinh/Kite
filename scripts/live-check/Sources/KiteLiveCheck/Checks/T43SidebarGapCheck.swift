import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// 43.8: in-sync with README.md open (so the editor's tab band holds a tab). The sidebar is hidden by View > Tool
/// Windows > Files (AXPress; shown → focused → hidden, at most three presses) until no "Sidebar" group is left; the
/// rail must still show. Pass: from the window's zoom button (`AXZoomButton`'s frame) to the editor tab band
/// ("Editor tabs") there are at least `Layout.windowButtonsPanelGap` = 12 pt. The band's frame is the AX stand-in for
/// the card's drawn edge (the catalog's manual part; the main pane's frame is reported too). The sidebar is shown
/// again by the same menu item.
struct T43SidebarGapCheck: Check {
    let id = "43.8"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        var hid = false
        return try await t43.terminal.session(cleanup: {
            if hid {
                await t43.terminal
                    .logging("showing the sidebar again") { _ = try await toggleSidebar(t43, visible: true) }
            }
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.open(FixtureContents.inSyncRepo)
            try await t43.terminal.openFromTree(FixtureContents.readmeFile)
            hid = try await toggleSidebar(t43, visible: false)
            verdict.require(
                hid,
                "the sidebar is hidden",
                seen: hid ? "no \"\(T43Labels.sidebar)\" group" : "still shows"
            )
            guard hid else { return }
            let window = try t43.terminal.window()
            let rail = t43.workspace.rail(in: window)
            verdict.require(rail != nil, "the rail shows", seen: "rail " + TerminalAX.describe(rail))
            measure(t43, window, &verdict)
            _ = await context.screenshot()
        })
    }

    @MainActor
    private func sidebarShows(_ t43: T43Driver) throws -> Bool {
        try AXSearch.first(AXQuery(label: T43Labels.sidebar), under: t43.terminal.window()) != nil
    }

    /// Presses View > Tool Windows > Files until the sidebar's visibility is `visible`; returns whether it is.
    @MainActor
    private func toggleSidebar(_ t43: T43Driver, visible: Bool) async throws -> Bool {
        for _ in 0 ..< Limits.t43SidebarTogglePresses {
            guard try sidebarShows(t43) != visible else { break }
            try t43.context.gate.pressMenuItem(T43Labels.filesToolWindowMenu)
            _ = try await Waiter.until(timeout: Timing.terminalUIWait) { try sidebarShows(t43) == visible }
        }
        return try sidebarShows(t43) == visible
    }

    @MainActor
    private func measure(_ t43: T43Driver, _ window: AXElement, _ verdict: inout TerminalVerdict) {
        let zoom = window.element(kAXZoomButtonAttribute).flatMap(TerminalAX.frame(of:))
        let band = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window).flatMap(TerminalAX.frame(of:))
        let main = t43.terminal.mainBottomSplit(in: window).flatMap { TerminalAX.frame(of: $0.main) }
        verdict.note("main pane \(main.map(TerminalGeometry.describe) ?? "no frame")")
        guard let zoom, let band else {
            verdict.require(
                false,
                "the zoom button and the editor tab band have frames",
                seen: "zoom \(zoom.map(TerminalGeometry.describe) ?? "none"), band "
                    + (band.map(TerminalGeometry.describe) ?? "none")
            )
            return
        }
        let gap = T43Gap.gap(zoomButton: zoom, panelLeadingEdge: band.minX)
        verdict.require(
            T43Gap.keeps(gap, minimum: Limits.t43ZoomPanelGap, tolerance: Limits.terminalFrameTolerance),
            "at least \(Int(Limits.t43ZoomPanelGap)) pt from the zoom button to the editor card",
            seen: "gap \(gap) pt (zoom ends at x \(zoom.maxX), band starts at x \(band.minX))"
        )
    }
}
