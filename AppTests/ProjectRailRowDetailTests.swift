import CoreKit
import Foundation
@testable import Kite
import Testing

/// The expanded row's second line (render 03) and the foreground job name it shows (brief 28b).
struct ProjectRailRowDetailTests {
    private static let home = URL(filePath: "/home/tester", directoryHint: .isDirectory)
    private static let kite = URL(filePath: "/home/tester/Kite", directoryHint: .isDirectory)
    private static let running = ProjectTerminalStatus(isTerminalRunning: true, claude: .none)

    private func text(_ item: ProjectRailItem, language: String = "en") throws -> String {
        try ProjectRailRowDetail.text(
            for: item, home: Self.home, bundle: LocalizationBundle.bundle(for: language),
            locale: Locale(identifier: language)
        )
    }

    @Test func dirtyShowsTheChangedCountEvenWithATerminalJob() throws {
        let item = ProjectRailItem(
            url: Self.kite, snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 12),
            terminal: Self.running, foregroundProcess: "node"
        )
        #expect(try text(item) == "main · 12 changed")
        #expect(try text(item, language: "vi") == "main · 12 thay đổi")
        let one = ProjectRailItem(
            url: Self.kite, snapshot: ProjectRailSnapshot(branch: "develop", changedFileCount: 1), terminal: .idle
        )
        #expect(try text(one) == "develop · 1 changed")
    }

    @Test func terminalOnlyShowsTheForegroundJob() throws {
        let item = ProjectRailItem(
            url: Self.kite, snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 0),
            terminal: Self.running, foregroundProcess: "npm"
        )
        #expect(try text(item) == "main · npm")
    }

    @Test func cleanShowsTheBranchAlone() throws {
        let item = ProjectRailItem(
            url: Self.kite, snapshot: ProjectRailSnapshot(branch: "master", changedFileCount: 0), terminal: .idle,
            foregroundProcess: "stale" // Ignored: no terminal job runs.
        )
        #expect(item.foregroundProcess == nil)
        #expect(try text(item) == "master")
    }

    @Test func noRepositoryShowsThePopoverPath() throws {
        let idle = ProjectRailItem(
            url: Self.kite, snapshot: ProjectRailSnapshot(branch: nil, changedFileCount: 0), terminal: .idle
        )
        #expect(try text(idle) == "~/Kite")
        let busy = ProjectRailItem(
            url: URL(filePath: "/srv/api", directoryHint: .isDirectory),
            snapshot: ProjectRailSnapshot(branch: nil, changedFileCount: 0), terminal: Self.running,
            foregroundProcess: "make"
        )
        #expect(try text(busy) == "/srv/api · make")
    }

    @Test func foregroundProcessComesFromTheFirstRunningSession() {
        let activity = ProjectRailTerminalActivity(activities: [
            .idle, .running(processNames: ["npm", "node"]), .running(processNames: ["make"]),
        ])
        #expect(activity.foregroundProcess == "npm")
        #expect(activity.status.isTerminalRunning)
        // Claude's native installer is named by its version: shown as "claude".
        let claude = ProjectRailTerminalActivity(activities: [.running(processNames: ["2.1.3"], includesClaude: true)])
        #expect(claude.foregroundProcess == "claude")
        #expect(ProjectRailTerminalActivity(activities: [.idle]) == .idle)
        #expect(ProjectRailTerminalActivity(activities: [.running(processNames: [])]).foregroundProcess == nil)
    }
}
