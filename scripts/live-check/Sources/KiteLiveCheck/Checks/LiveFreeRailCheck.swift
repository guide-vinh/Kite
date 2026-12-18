import Foundation
import LiveCheckCore

/// LF.rail (LIVEFREE): p1, p2 and p3 open in one project window; the rail's tiles are read by AX and the window is
/// captured by its id (in background mode while another app is frontmost); the PNG must not be blank. The look of
/// the rail stays a person's (or a render review's) judgement.
struct LiveFreeRailCheck: Check {
    let id = "LF.rail"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let names = LiveFreeLabels.railProjects
        do {
            try await workspace.openKiteProjects(names)
            let outcome = try await verdict(context, workspace, names: names)
            await workspace.endSession(stopping: [])
            return outcome
        } catch {
            await workspace.endSession(stopping: [])
            throw error
        }
    }

    @MainActor
    private func verdict(
        _ context: CheckContext,
        _ workspace: V1Workspace,
        names: [String]
    ) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        _ = try await Waiter.until(timeout: Timing.projectOpenTimeout) {
            tileNames(workspace).count >= names.count
        }
        let shown = tileNames(workspace)
        verdict.require(
            shown == names, "the rail lists the projects in open order", seen: shown.joined(separator: ", ")
        )
        let shot = await context.screenshot(windowTitle: workspace.frontWindow?.title)
        context.resultScreenshot = shot
        let captured = shot.url != nil && shot.note?.contains(ScreenshotResult.blankNote) != true
        verdict.require(
            captured, "the project window is captured and not blank",
            seen: shot.url?.lastPathComponent ?? shot.note ?? "none"
        )
        return verdict.outcome
    }

    @MainActor
    private func tileNames(_ workspace: V1Workspace) -> [String] {
        workspace.frontWindow.map { workspace.tiles(in: $0).compactMap(\.label) } ?? []
    }
}
