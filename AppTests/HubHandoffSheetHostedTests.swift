import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// G9, Send to Coordinator…'s sheet in a real project window (harbor, its terminal a `FocusableView`; fakes only, no
/// real hub and no shell): its buttons are found in the accessibility tree as an assistive app finds them; Esc and
/// Cancel close it, give the keyboard back and write nothing; one click on Save and Type Line writes the file once and
/// types the line; and the latency from the trigger to the sheet with its buttons (timing budget). A change on the
/// sessions board meanwhile never opens a sheet: only the user's trigger does.
@MainActor
@Suite(.serialized)
struct HubHandoffSheetHostedTests {
    /// From the trigger (the menu item's action) to the sheet up with its Save button exposed: one SwiftUI state change
    /// and the sheet's presentation. Measured locally in the report; the budget leaves room for a loaded runner.
    private static let triggerToSheetBudget: TimeInterval = 1.0
    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
    private static let harbor = ProjectWindowsFixture.harbor
    private static let hub = URL(filePath: "/Developer/Kite Hub", directoryHint: .isDirectory)

    @MainActor
    private struct Host {
        let fixture: ProjectWindowsFixture
        let window: NSWindow
        let terminal: NSView
        let handoff: HubHandoffViewModel
        let writer: FakeHubHandoffWriter
        let typed: TypedLines
        let sheetHost: SheetProbe

        var target: TerminalNotificationTarget? {
            fixture.workspace(HubHandoffSheetHostedTests.harbor)?.terminal.selectedTabID.map {
                TerminalNotificationTarget(project: HubHandoffSheetHostedTests.harbor, tab: $0)
            }
        }
    }

    @MainActor
    final class TypedLines {
        var lines: [String] = []
    }

    private func host() async throws -> Host {
        let terminal = FocusableView()
        let fixture = ProjectWindowsFixture(target: .newWindow, sessions: [FakeTerminalSession(
            title: "harbor", view: terminal
        )])
        let writer = FakeHubHandoffWriter()
        let typed = TypedLines()
        let handoff = Self.handoff(writer: writer, typed: typed)
        let id = fixture.windows.makeWindow(with: Self.harbor)
        let window = SnapshotRenderer.window(
            with: ZStack {
                ProjectWindowView(
                    windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
                )
            }
            .environment(\.hubHandoff, handoff),
            appearance: .aqua
        )
        window.makeKeyAndOrderFront(nil)
        #expect(await Poll.until { fixture.workspace(Self.harbor)?.terminal.tabs.count == 1 })
        #expect(await Poll.until { window.firstResponder === terminal }, "harbor's terminal has the keyboard")
        return Host(
            fixture: fixture, window: window, terminal: terminal, handoff: handoff, writer: writer, typed: typed,
            sheetHost: SheetProbe()
        )
    }

    private static func handoff(writer: FakeHubHandoffWriter, typed: TypedLines) -> HubHandoffViewModel {
        HubHandoffViewModel(.init(
            hubFolderPath: { hub.path(percentEncoded: false) },
            inspector: FakeCoordinatorHubFolderInspector(),
            hasAgent: { _ in true },
            isCoordinatorTab: { _ in false },
            session: { target in
                HubHandoffSession(
                    target: target, project: target.project, branch: "main", agent: .claude,
                    resumeID: "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10", state: .needsYou(reason: .input),
                    contextPercent: 71
                )
            },
            changes: { _ in .notTracked },
            writer: writer,
            reveal: { _ in },
            openCoordinator: { _ in },
            typePointer: { _, line in
                typed.lines.append(line)
                return true
            },
            report: { _, _ in true },
            logger: Logger(subsystem: "kite.tests", category: "HubHandoffSheetHostedTests")
        ))
    }

    /// Triggers the sheet as the menu item does and waits until it is up with its Save button exposed.
    private func openSheet(_ host: Host) async throws -> NSWindow {
        let target = try #require(host.target)
        await host.handoff.begin(target, reveal: false)
        #expect(await Poll.until { host.window.attachedSheet != nil }, "the sheet is up")
        let sheet = try #require(host.window.attachedSheet)
        _ = await host.sheetHost.button(HubHandoffText.send(), in: sheet)
        return sheet
    }

    private func close(_ host: Host) async {
        host.window.close()
        #expect(await Poll.until { host.fixture.workspaces.isEmpty })
    }

    @Test func bothButtonsAreExposedAndTheLineAndFileShow() async throws {
        let host = try await host()
        let sheet = try await openSheet(host)
        #expect(await host.sheetHost.button(HubHandoffText.cancel(), in: sheet) != nil, "Cancel is exposed")
        #expect(await host.sheetHost.button(HubHandoffText.send(), in: sheet) != nil, "Save and Type Line is exposed")
        let draft = try #require(host.handoff.draft)
        #expect(draft.line.hasPrefix("Read the handoff file '/Developer/Kite Hub/handoffs/"))
        #expect(await host.sheetHost.containsText(draft.line, in: sheet), "the exact line shows")
        #expect(
            await host.sheetHost.containsText(HubHandoffText.explanation(), in: sheet),
            "it says Return is not pressed"
        )
        host.handoff.cancel()
        #expect(await Poll.until { host.window.attachedSheet == nil })
        await close(host)
    }

    @Test func escClosesWritesNothingAndGivesTheKeyboardBack() async throws {
        let host = try await host()
        let sheet = try await openSheet(host)
        try await host.sheetHost.press(Self.escape, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "Esc closed the sheet")
        #expect(host.handoff.draft == nil)
        #expect(host.writer.written.isEmpty, "nothing was written")
        #expect(host.typed.lines.isEmpty, "nothing was typed")
        #expect(await Poll.until { host.window.firstResponder === host.terminal }, "back to the terminal")
        await close(host)
    }

    @Test func pressingCancelWritesNothing() async throws {
        let host = try await host()
        let sheet = try await openSheet(host)
        let cancel = try #require(await host.sheetHost.button(HubHandoffText.cancel(), in: sheet))
        host.sheetHost.pressAccessibly(cancel)
        #expect(await Poll.until { host.window.attachedSheet == nil })
        #expect(host.writer.written.isEmpty)
        #expect(host.typed.lines.isEmpty)
        await close(host)
    }

    @Test func oneClickOnSaveWritesOnceAndTypesTheLine() async throws {
        let host = try await host()
        let sheet = try await openSheet(host)
        let draft = try #require(host.handoff.draft)
        let send = try #require(await host.sheetHost.button(HubHandoffText.send(), in: sheet))
        let point = host.sheetHost.centre(of: send, in: sheet)
        #expect(try FirstClickProbe.takesFirstClick(at: point, in: sheet), "the sheet takes the first click")
        try FirstClickProbe.click(at: point, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "one click closed the sheet")
        #expect(await Poll.until { host.typed.lines == [draft.line] }, "\(host.typed.lines)")
        #expect(host.writer.written.keys.map(\.self) == [draft.file])
        #expect(host.writer.written[draft.file]?.contains("- Waiting for: input") == true)
        await close(host)
    }

    @Test func boardChangesNeverOpenTheSheet() async throws {
        let host = try await host()
        host.handoff.refreshHubFolder()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(host.window.attachedSheet == nil, "only the user's trigger opens it")
        #expect(host.window.firstResponder === host.terminal, "no focus steal")
        await close(host)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func theSheetShowsWithinTheBudget() async throws {
        let host = try await host()
        let target = try #require(host.target)
        let start = ProcessInfo.processInfo.systemUptime
        await host.handoff.begin(target, reveal: false)
        var sheet: NSWindow?
        _ = await Poll.until(timeout: .seconds(3)) {
            sheet = host.window.attachedSheet
            return sheet != nil
        }
        let shown = try #require(sheet, "the sheet is up")
        #expect(await host.sheetHost.button(HubHandoffText.send(), in: shown) != nil)
        let seconds = ProcessInfo.processInfo.systemUptime - start
        print("[HubHandoffSheetHostedTests] trigger to sheet: \(Int(seconds * 1000)) ms") // The report's number.
        #expect(seconds < Self.triggerToSheetBudget, "trigger to sheet: \(Int(seconds * 1000)) ms")
        host.handoff.cancel()
        #expect(await Poll.until { host.window.attachedSheet == nil })
        await close(host)
    }
}
