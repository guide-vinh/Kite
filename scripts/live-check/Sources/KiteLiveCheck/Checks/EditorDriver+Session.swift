import Foundation
import LiveCheckCore

/// The frame of every editor-group check: fixtures restored, project opened, the steps, then the project closed and
/// the fixtures restored again, also when a step fails. A step that throws a check-level error (an element not found,
/// a timeout, a refused Accessibility action) becomes a failed fact next to the facts already established; focus loss,
/// a run abort and cancellation go on to the runner unchanged. `cleanup` puts back what the steps changed in the copy
/// (settings, appearance, window size); it runs after the steps whether they finished or stopped at a check-level
/// error.
extension EditorDriver {
    func session(
        _ projects: [String],
        restore: () throws -> Void,
        cleanup: (() async throws -> Void)? = nil,
        _ steps: (inout EditorVerdict) async throws -> Void
    ) async throws -> CheckOutcome {
        try restore()
        var verdict = EditorVerdict()
        do {
            for project in projects {
                try await openProject(project)
            }
            try await steps(&verdict)
        } catch {
            guard Self.isCheckLevel(error) else {
                // try?: best effort only; the error that stops the check is the one rethrown here.
                try? restore()
                throw error
            }
            verdict.expect(false, "stopped: \(error.localizedDescription)")
        }
        if let cleanup {
            do {
                try await cleanup()
            } catch where Self.isCheckLevel(error) {
                verdict.expect(false, "clean-up: \(error.localizedDescription)")
            }
        }
        for project in projects.reversed() {
            try await closeProject(project)
        }
        try restore()
        return verdict.outcome
    }

    /// Errors that end only this check (recorded as a failed fact), as opposed to focus loss, aborts and signals.
    static func isCheckLevel(_ error: any Error) -> Bool {
        switch error {
        case let gate as InputGateError:
            switch gate {
            case .focusLost, .screenLocked, .runAborted, .needsFocus, .needsIdle: false
            case .elementNotInCopy, .accessibilityFailed, .eventCreationFailed, .menuItemNotFound, .hookNoReply,
                 .pointerTaken: true
            }
        case is EditorCheckError: true
        default: false
        }
    }

    /// Quits and relaunches the copy with `appearance`, opening `project`, and waits for its window. The project
    /// window is closed first so no quit question (unsaved file, running process) can come up.
    func relaunch(_ appearance: Appearance, showing project: String) async throws {
        try await closeProject(project)
        try await context.relaunch(appearance: appearance, opening: [context.fixture(project)])
        guard try await Waiter.until(timeout: EditorTiming.projectOpenWait, { projectWindow(project) != nil }) else {
            throw EditorCheckError.timedOut("window of \(project) after relaunching \(appearance.rawValue)")
        }
    }

    /// Back to the appearance the check started with; a project window the copy restores by itself is closed again.
    func relaunchBack(to appearance: Appearance, closing project: String) async throws {
        try await closeProject(project)
        try await context.relaunch(appearance: appearance)
        if try await Waiter.until(timeout: EditorTiming.questionWait, { projectWindow(project) != nil }) {
            try await closeProject(project)
        }
    }
}
