import CoreKit
import Foundation
@testable import Kite
import Testing

/// The branch popup's date cells in the renders are fixed: the fixture's dates come from a constant and the popup reads
/// the injected clock, never the wall clock, so a render made on another day shows the same text.
@MainActor
struct BranchRenderDateTests {
    private static let ages: [TimeInterval] = [120, 3900, 86400 * 1.2, 86400 * 2.2, 86400 * 8, 86400 * 40]

    /// The rows' dates of a popup over the fixture's branches, read with `clock`.
    private func dates(clock: BranchPopupClock) async -> [String] {
        let root = URL(filePath: "/Developer/Dates", directoryHint: .isDirectory)
        let fixture = WorkspaceFixture(
            gitResult: .success(GitStatusFactory.status()), watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        fixture.branches.setBranches(.success(BranchSnapshotWindow.branches))
        let workspace = fixture.makeWorkspace(project: root, branchClock: clock)
        await workspace.start()
        await workspace.git.waitUntilIdle()
        workspace.branchPopup.present()
        await workspace.branchPopup.loadTask?.value
        return workspace.branchPopup.content.rows.map(\.date)
    }

    private func clock(addingDays days: Double) -> BranchPopupClock {
        let fixed = BranchSnapshotWindow.clock
        let now = BranchSnapshotWindow.fixedNow.addingTimeInterval(86400 * days)
        return BranchPopupClock(now: { now }, calendar: fixed.calendar)
    }

    @Test func theFixturesDatesComeFromTheConstant() async throws {
        let dates = BranchSnapshotWindow.branches.map(\.lastCommitDate)
        #expect(dates == Self.ages.map { BranchSnapshotWindow.fixedNow.addingTimeInterval(-$0) })
        try await Task.sleep(for: .seconds(1))
        #expect(BranchSnapshotWindow.branches.map(\.lastCommitDate) == dates, "reading them later changes nothing")
    }

    /// The closest to two calendar days that can run today: the same fixture under two different clocks. With the fixed
    /// clock the cells are the design's; moved days later they change, so the text does come from the injected clock.
    @Test func theCellsFollowTheInjectedClockAndNotTheWallClock() async throws {
        let fixed = BranchSnapshotWindow.clock
        let first = await dates(clock: fixed)
        let again = await dates(clock: fixed)
        #expect(first == again)
        let last = try BranchRelativeDate.text(
            #require(BranchSnapshotWindow.branches.last?.lastCommitDate), now: BranchSnapshotWindow.fixedNow,
            calendar: fixed.calendar
        )
        #expect(first == ["2 min ago", "1 h ago", "Yesterday", "2 days ago", "Last week", last])
        #expect(await dates(clock: clock(addingDays: 3)) != first)
    }

    /// The fixture's calendar is UTC, so the cells do not depend on the time zone of the machine.
    @Test func theFixedClocksCalendarIsUTC() {
        #expect(BranchSnapshotWindow.clock.calendar.timeZone.secondsFromGMT() == 0)
    }
}
