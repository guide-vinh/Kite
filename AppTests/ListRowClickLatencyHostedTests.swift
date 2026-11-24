import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// UX1-14: the double-click gesture on the file tree and Changes rows
/// (`simultaneousGesture(TapGesture(count: 2))`) does not hold back a single click's selection, which is what opens
/// the preview tab. A gesture that waited for a possible second click would select only after the double-click
/// interval; here each single click (through `NSApp.sendEvent`, the row taking the first click, UX1-12) selects in
/// well under it.
@MainActor
@Suite(.serialized)
struct ListRowClickLatencyHostedTests {
    /// Clicks per list: on alternating rows, so each one changes the selection.
    private static let clicks = 6
    /// A single click must select well within the double-click interval (half of it: a wait would take all of it).
    private static var bound: TimeInterval {
        NSEvent.doubleClickInterval / 2
    }

    private func shot(_ tab: SidebarTab) async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = tab
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// Seconds from the click's mouse-down until `selected()` holds, polled every main turn.
    private func secondsToSelect(
        row: Int, in outline: NSOutlineView, window: NSWindow, selected: @escaping @MainActor @Sendable () -> Bool
    ) async throws -> TimeInterval {
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: FirstClickProbe.centre(ofRow: row, in: outline), in: window)
        let didSelect = await Poll.until(timeout: .seconds(2), selected)
        #expect(didSelect, "row \(row) selected")
        return ProcessInfo.processInfo.systemUptime - start
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aTreeRowSelectsOnASingleClickWithoutWaitingForADoubleClick() async throws {
        let shot = try await shot(.files)
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let rows = shot.workspace.tree.rows
        try #require(rows.count > 2)
        var slowest: TimeInterval = 0
        for click in 0 ..< Self.clicks {
            let row = 1 + click % 2
            let url = rows[row].node.url
            let seconds = try await secondsToSelect(row: row, in: outline, window: shot.window) {
                shot.workspace.selection == url
            }
            slowest = max(slowest, seconds)
            try await Task.sleep(for: .seconds(NSEvent.doubleClickInterval)) // The next click is a new one.
        }
        #expect(slowest < Self.bound, "slowest single click: \(Int(slowest * 1000)) ms")
        await shot.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aChangesRowSelectsOnASingleClickWithoutWaitingForADoubleClick() async throws {
        let shot = try await shot(.changes)
        shot.workspace.changes.onOpen = nil // The fake project has no such files to show.
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let last = outline.numberOfRows - 1 // The two file rows are the last two.
        var slowest: TimeInterval = 0
        for click in 0 ..< Self.clicks {
            let row = last - click % 2
            let before = shot.workspace.changes.selection
            let seconds = try await secondsToSelect(row: row, in: outline, window: shot.window) {
                let now = shot.workspace.changes.selection
                return now.count == 1 && now != before
            }
            slowest = max(slowest, seconds)
            try await Task.sleep(for: .seconds(NSEvent.doubleClickInterval))
        }
        #expect(slowest < Self.bound, "slowest single click: \(Int(slowest * 1000)) ms")
        await shot.close()
    }
}
