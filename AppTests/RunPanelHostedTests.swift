import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Run segment in a real project window (step 47; fakes only, no shell starts), the interaction pass of the brief:
/// a single click on a task row selects it at once (the row's hover and its double-click gesture hold nothing back),
/// Return on the focused list runs the selected task, and the run's terminal takes the keyboard (the list does not keep
/// it). Keys go through the window (`NSWindow.sendEvent`): the hosted test app is never the active app.
@MainActor
@Suite(.serialized)
struct RunPanelHostedTests {
    /// `kVK_Return` of `HIToolbox/Events.h`.
    private static let returnKeyCode: UInt16 = 36
    /// How long one click may take to select a row: half the double-click interval (a wait would take all of it).
    private static var bound: TimeInterval {
        NSEvent.doubleClickInterval / 2
    }

    private struct Harness {
        let fixture: RunPanelFixture
        let window: NSWindow
        let list: NSOutlineView
    }

    private func make() async throws -> Harness {
        let fixture = await RunPanelFixture(sidebarTab: .run)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: fixture.workspace), appearance: .aqua
        )
        window.orderFront(nil)
        #expect(await Poll.until { fixture.run.detection != nil }, "the first appearance detected the tasks")
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let list = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: window.contentView) {
            !$0.isHiddenOrHasHiddenAncestor
        })
        return Harness(fixture: fixture, window: window, list: list)
    }

    private func close(_ harness: Harness) {
        harness.window.close()
        harness.fixture.workspace.close()
    }

    /// The list's rows that select a task when clicked, with the seconds each click took to select.
    private func clickEveryRow(_ harness: Harness) async throws -> [TimeInterval] {
        var seconds: [TimeInterval] = []
        for row in 0 ..< harness.list.numberOfRows {
            let before = harness.fixture.run.selection
            let start = ProcessInfo.processInfo.systemUptime
            try FirstClickProbe.click(at: FirstClickProbe.centre(ofRow: row, in: harness.list), in: harness.window)
            let selected = await Poll.until(timeout: .milliseconds(500)) {
                guard case .task = harness.fixture.run.selection else { return false }
                return harness.fixture.run.selection != before
            }
            if selected {
                seconds.append(ProcessInfo.processInfo.systemUptime - start)
            }
            try await Task.sleep(for: .seconds(NSEvent.doubleClickInterval)) // The next click is a new one.
        }
        return seconds
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aTaskRowSelectsOnASingleClickWithoutWaitingForADoubleClick() async throws {
        let harness = try await make()
        let seconds = try await clickEveryRow(harness)
        #expect(seconds.count == RunPanelFixture.taskCount, "every task row selects on one click: \(seconds)")
        #expect((seconds.max() ?? .infinity) < Self.bound, "slowest single click: \(seconds)")
        #expect(harness.fixture.run.latestRun == nil, "a single click runs nothing")
        close(harness)
    }

    @Test func returnRunsTheSelectedTaskAndItsTerminalTakesTheKeyboard() async throws {
        let harness = try await make()
        let terminalView = FocusableView()
        harness.fixture.nextSession(view: terminalView)
        harness.fixture.workspace.toggleToolWindow(.run)
        #expect(await Poll.until { harness.window.firstResponder is NSTableView }, "the Run list has the keyboard")
        harness.fixture.run.selection = .task(RunPanelFixture.build.id)
        let key = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: harness.window.windowNumber, context: nil, characters: "\r",
            charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: Self.returnKeyCode
        ))
        harness.window.sendEvent(key)
        #expect(await Poll.until { harness.fixture.run.latestRun?.task == RunPanelFixture.build }, "Return ran it")
        #expect(
            await Poll.until { harness.window.firstResponder === terminalView },
            "the run's terminal has the keyboard, not the list: \(String(describing: harness.window.firstResponder))"
        )
        close(harness)
    }
}
