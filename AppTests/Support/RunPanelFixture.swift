import AppKit
import CoreKit
import Foundation
@testable import Kite

/// A workspace over fakes whose Run segment is ready to run tasks (step 47): the environment is loaded, the first
/// terminal tab is open, the detector answers `tasks`. `nextSession()` queues the fake session the next tab gets.
@MainActor
struct RunPanelFixture {
    static let project = URL(filePath: "/projects/maple", directoryHint: .isDirectory)
    static let build = ProjectTask(kind: .make, name: "build", detail: "Build the app", commandLine: "make build")
    static let lint = ProjectTask(kind: .packageScript(.pnpm), name: "lint", commandLine: "pnpm run lint")
    static let swiftTest = ProjectTask(kind: .swiftPackage, name: "test", commandLine: "swift test")
    static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    /// The detector's tasks unless a test gives others.
    static let defaultTasks = [build, lint, swiftTest]
    static let taskCount = defaultTasks.count

    let fixture = WorkspaceFixture()
    let workspace: WorkspaceViewModel

    var run: RunPanelViewModel {
        workspace.run
    }

    init(
        project: URL = Self.project,
        tasks: [ProjectTask] = Self.defaultTasks,
        failures: [ProjectTaskSourceFailure] = [],
        sidebarTab: SidebarTab? = nil
    ) async {
        await fixture.taskDetector.set(tasks: tasks, failures: failures)
        if let sidebarTab {
            fixture.store.set(sidebarTab, for: AppSettings.sidebarToolWindow)
        }
        workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
    }

    /// The session the next tab gets, with shell integration `status` already reported.
    @discardableResult
    func nextSession(status: ShellIntegrationStatus = .active, view: AnyObject = NSView()) -> FakeTerminalSession {
        let session = FakeTerminalSession(view: view)
        session.simulateShellIntegrationStatus(status)
        fixture.sessionProvider.queued.append(session)
        return session
    }

    /// Detects the tasks as the first appearance of the segment does, and waits for the answer.
    func detect() async {
        run.viewAppeared()
        await run.detectionTask?.value
    }

    static func command(_ text: String, exitStatus: Int32?) -> ShellCommand {
        ShellCommand(text: text, startedAt: start, finishedAt: exitStatus == nil ? nil : start, exitStatus: exitStatus)
    }
}
