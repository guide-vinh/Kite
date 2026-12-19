import AppKit
import CoreGraphics
import Foundation
import LiveCheckCore

/// DT.pointer (DRAGTABS fix, PO on 0.1.9): with the real pointer, in the editor-sample project (three files, two
/// terminals): file tabs reorder, a terminal goes from the panel to the editor strip and back, the pills reorder, the
/// column divider resizes the sidebar, and only empty strip space moves the window. Before and after each drag the
/// window frame, tab order and sidebar frame are logged and the window captured (`DragPointerDriver.record`). Each
/// drag runs only while the person has been idle `Timing.dtPointerMinimumIdle` and the copy's window is under both
/// ends; otherwise NOT RUN with the reason.
struct DragPointerCheck: Check {
    let id = "DT.pointer"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = DragPointerDriver(tabs: TermTabDriver(context: context))
        var refused: String?
        let outcome = try await driver.tabs.terminal.session(cleanup: {
            await driver.tabs.l2.t43.finishClean()
        }, { verdict in
            let missing = try await driver.setUp()
            await driver.record("setup")
            verdict.require(missing == nil, missing ?? "the setup", seen: driver.readout())
            guard missing == nil else { return }
            let steps: [@MainActor (DragPointerDriver, inout TerminalVerdict) async throws -> String?] = [
                Self.reorderFiles, Self.reorderPills, Self.terminalUpAndDown, Self.divider, Self.emptyStripSpace,
            ]
            for step in steps {
                refused = try await step(driver, &verdict)
                guard refused == nil, !verdict.hasFailed else { return }
            }
            await driver.tabs.terminal.captureProjectWindow()
        })
        return refused.map { .notRun("pointer drag not allowed: \($0)") } ?? outcome
    }

    /// (a) The first file tab dropped after the last one.
    @MainActor
    private static func reorderFiles(_ driver: DragPointerDriver, _ verdict: inout TerminalVerdict) async throws
        -> String?
    {
        let chips = driver.fileChips()
        guard chips.map(\.name) == DragPointerDriver.files, let first = chips.first, let last = chips.last else {
            verdict.require(false, "the three file tabs in opening order", seen: driver.readout())
            return nil
        }
        let window = driver.windowFrame()
        let end = CGPoint(x: last.frame.maxX - Limits.dtPointerDropInset, y: last.frame.midY)
        if let refusal = try await driver.drag(from: center(first.frame), to: end) {
            return refusal
        }
        await driver.record("a. file tabs")
        let expected = Array(DragPointerDriver.files.dropFirst()) + [DragPointerDriver.files[0]]
        verdict.require(
            driver.fileChips().map(\.name) == expected, "the first file tab is now last", seen: driver.readout()
        )
        requireWindowStill(driver, window, &verdict)
        return nil
    }

    /// (c) The first pill, selected, dropped after the second: the selected pill is now the second.
    @MainActor
    private static func reorderPills(_ driver: DragPointerDriver, _ verdict: inout TerminalVerdict) async throws
        -> String?
    {
        try await driver.tabs.l2.t43.select(0)
        let pills = driver.tabs.panelPills().compactMap(TerminalAX.frame(of:))
        guard pills.count == 2, driver.selectedPill() == 0 else {
            verdict.require(false, "two pills, the first selected", seen: driver.readout())
            return nil
        }
        let window = driver.windowFrame()
        let end = CGPoint(x: pills[1].maxX - Limits.dtPointerDropInset, y: pills[1].midY)
        if let refusal = try await driver.drag(from: center(pills[0]), to: end) {
            return refusal
        }
        await driver.record("c. pills")
        verdict.require(driver.selectedPill() == 1, "the dragged (selected) pill is now second", seen: driver.readout())
        requireWindowStill(driver, window, &verdict)
        return nil
    }

    /// (b) A pill onto the editor strip's first slot, then that terminal tab onto the panel header's "+".
    @MainActor
    private static func terminalUpAndDown(_ driver: DragPointerDriver, _ verdict: inout TerminalVerdict) async throws
        -> String?
    {
        guard let pill = driver.tabs.panelPills().first.flatMap(TerminalAX.frame(of:)),
              let strip = driver.strip().flatMap(TerminalAX.frame(of:))
        else {
            verdict.require(false, "a pill and the editor strip on screen", seen: driver.readout())
            return nil
        }
        let window = driver.windowFrame()
        let up = CGPoint(x: strip.minX + Limits.dragTabsEditorDropInset, y: strip.midY)
        if let refusal = try await driver.drag(from: center(pill), to: up) {
            return refusal
        }
        await driver.record("b. terminal up")
        let isUp = try await driver.tabs.waitForPlacement(top: 1, panel: 1)
        verdict.require(isUp, "the pill is a terminal tab in the editor strip", seen: driver.readout())
        guard isUp, let chip = driver.tabs.editorTerminalTabs().first.flatMap(TerminalAX.frame(of:)),
              let windowElement = driver.tabs.workspace.frontWindow,
              let plus = TerminalAX.button(TerminalLabels.newTabButton, under: windowElement)
                  .flatMap(TerminalAX.frame(of:))
        else { return nil }
        if let refusal = try await driver.drag(from: center(chip), to: center(plus)) {
            return refusal
        }
        await driver.record("b. terminal down")
        let isDown = try await driver.tabs.waitForPlacement(top: 0, panel: 2)
        verdict.require(isDown, "dragged back, it is a pill again", seen: driver.readout())
        requireWindowStill(driver, window, &verdict)
        return nil
    }

    /// (d) The column divider, mid-window (below the title-bar row), dragged left, then back right: the sidebar
    /// narrows, then widens back. Left first: at the default width the sidebar may already be at its largest allowed
    /// width on a small screen (it gives way to the main area), never at its smallest.
    @MainActor
    private static func divider(_ driver: DragPointerDriver, _ verdict: inout TerminalVerdict) async throws -> String? {
        let window = driver.windowFrame()
        for (label, move) in [("narrower", -Limits.dtPointerDividerMove), ("wider", Limits.dtPointerDividerMove)] {
            guard let sidebar = driver.sidebarFrame() else {
                verdict.require(false, "the sidebar pane", seen: driver.readout())
                return nil
            }
            let start = CGPoint(x: sidebar.maxX + Limits.dtPointerDropInset / 2, y: sidebar.midY)
            let end = CGPoint(x: start.x + move, y: start.y)
            if let refusal = try await driver.drag(from: start, to: end) {
                return refusal
            }
            await driver.record("d. divider \(label)")
            let after = driver.sidebarFrame()
            verdict.require(
                after.map { DragPointerFrames.widened(sidebar, $0, by: move) } == true,
                "the sidebar is \(Int(Limits.dtPointerDividerMove)) pt \(label)", seen: driver.readout()
            )
            guard !verdict.hasFailed else { break }
        }
        requireWindowStill(driver, window, &verdict)
        return nil
    }

    /// (e) Empty strip space right of the last tab moves the window; a second drag moves it back.
    @MainActor
    private static func emptyStripSpace(_ driver: DragPointerDriver, _ verdict: inout TerminalVerdict) async throws
        -> String?
    {
        try await makeRoomBelow(driver)
        guard let last = driver.fileChips().last?.frame, let window = driver.windowFrame() else {
            verdict.require(false, "the file tabs and the window", seen: driver.readout())
            return nil
        }
        let start = CGPoint(x: last.maxX + Limits.dtPointerEmptyInset, y: last.midY)
        let delta = CGVector(dx: Limits.dtPointerMove, dy: Limits.dtPointerMove / 2)
        let end = CGPoint(x: start.x + delta.dx, y: start.y + delta.dy)
        if let refusal = try await driver.drag(from: start, to: end) {
            return refusal
        }
        await driver.record("e. empty strip space")
        let moved = driver.windowFrame().map { DragPointerFrames.moved(window, $0, by: delta) } == true
        verdict.require(moved, "the window moved with the drag", seen: driver.readout())
        if moved, let refusal = try await driver.drag(from: end, to: start) {
            return refusal
        }
        await driver.record("e. moved back")
        return nil
    }

    /// On a small screen (a hosted runner's 1024×768) the window fills the screen's visible height, and the window
    /// server stops a window drag at the Dock: the window is made shorter by `AXSize` (width unchanged, so the divider
    /// step's sidebar range stays the same) until the move fits above the visible bottom. A large screen is untouched.
    @MainActor
    private static func makeRoomBelow(_ driver: DragPointerDriver) async throws {
        guard let window = driver.windowFrame(), let screen = NSScreen.screens.first,
              let element = driver.tabs.workspace.frontWindow
        else { return }
        // AX frames are top-left global coordinates: the visible bottom is the screen height minus the Dock's band.
        let visibleBottom = screen.frame.height - screen.visibleFrame.minY
        let room = visibleBottom - window.maxY
        let needed = Limits.dtPointerMove / 2 + Limits.dtPointerFrameTolerance
        guard room < needed else { return }
        let size = CGSize(width: window.width, height: window.height - (needed - room) - Limits.dtPointerMove)
        let got = try await driver.tabs.terminal.resize(element, to: size)
        driver.context.log("e. made room below: window \(Int(window.width))×\(Int(window.height)) → "
            + "\(Int(got.width))×\(Int(got.height)) (visible bottom \(Int(visibleBottom)))")
    }

    @MainActor
    private static func requireWindowStill(
        _ driver: DragPointerDriver, _ before: CGRect?, _ verdict: inout TerminalVerdict
    ) {
        let still = zip(before, driver.windowFrame()).map { DragPointerFrames.unchanged($0, $1) } ?? false
        verdict.require(
            still, "the window did not move",
            seen: "before \(DragPointerFrames.describe(before)), "
                + "after \(DragPointerFrames.describe(driver.windowFrame()))"
        )
    }

    private static func center(_ frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.midY)
    }
}

/// `zip` for two optionals.
private func zip<A, B>(_ first: A?, _ second: B?) -> (A, B)? {
    guard let first, let second else { return nil }
    return (first, second)
}
