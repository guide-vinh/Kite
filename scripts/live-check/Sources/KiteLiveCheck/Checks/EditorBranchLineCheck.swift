import ApplicationServices
import Foundation
import LiveCheckCore

/// E — Branch line, projects in-sync then ahead (opened into the same window: "Open projects in" is "Current window"
/// by default). Reads only: the branch button's Accessibility label, which Kite builds from the same counts as the
/// drawn line (`SidebarBranchLine`: "Branch main" in sync, "Branch main, 1 ahead" one ahead). Asserts no zero count in
/// either and
/// exactly one ahead, none behind for ahead. The drawn glyphs ("↑1", no "↑0 ↓0") are not in Accessibility: the
/// screenshot of each is for a person.
struct EditorBranchLineCheck: Check {
    let id = "E"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let inSync = FixtureContents.inSyncRepo
        let ahead = FixtureContents.aheadRepo
        return try await driver.session([inSync], restore: {}) { verdict in
            let syncLabel = try await branchLabel(driver, inSync) {
                EditorBranchLabel.branch($0) == EditorBranchLabel.spokenBranch(FixtureContents.branch)
            }
            verdict.expect(
                !EditorBranchLabel.showsZeroCount(syncLabel) && EditorBranchLabel.ahead(syncLabel) == nil
                    && EditorBranchLabel.behind(syncLabel) == nil,
                "in-sync branch line \"\(syncLabel)\": no counts"
            )
            try await driver.screenshot("in-sync branch line")
            try await driver.openProject(ahead)
            let aheadLabel = try await branchLabel(driver, ahead) { EditorBranchLabel.ahead($0) != nil }
            verdict.expect(
                !EditorBranchLabel.showsZeroCount(aheadLabel) && EditorBranchLabel.ahead(aheadLabel) == 1
                    && EditorBranchLabel.behind(aheadLabel) == nil,
                "ahead branch line \"\(aheadLabel)\": 1 ahead, no behind"
            )
            try await driver.screenshot("ahead branch line")
            try await driver.closeProject(ahead)
        }
    }

    /// The label of the branch button of `project`'s window once it satisfies `ready` (the status has loaded).
    private func branchLabel(_ driver: EditorDriver, _ project: String, ready: (String) -> Bool) async throws
        -> String
    {
        var label: String?
        let found = try await Waiter.until(timeout: EditorTiming.gitStatusWait) {
            label = driver.projectWindow(project).flatMap { window in
                EditorAX.named(
                    prefix: EditorBranchLabel.spokenBranch(FixtureContents.branch), roles: [kAXButtonRole],
                    under: window
                )?.label
            }
            return label.map(ready) ?? false
        }
        guard found, let label else {
            let outline = WindowOutline(context: driver.context)
                .record(driver.projectWindow(project), reason: "branch line of \(project)")
            throw EditorCheckError.timedOut("branch line of \(project) (last: \(label ?? "none")); \(outline)")
        }
        driver.context.log("branch line of \(project): \(label)")
        return label
    }
}
