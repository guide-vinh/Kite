import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Two real project windows for the sessions board's hosted tests (G3-B): harbor in one, meadow in the other, each
/// with one terminal tab (a `FocusableView` standing in for the terminal view), and an app-wide board whose rows
/// name those real tabs (a fake source: both tabs need the user, harbor's for longer) and whose open goes through the
/// real `TerminalNotificationRouter`, which brings the tab's window forward. Review is recorded (G2's review is
/// covered by `SessionsBoardRoutingTests`). Fakes only.
@MainActor
struct SessionsBoardHost {
    final class Recorder {
        var reviewed: [TerminalNotificationTarget] = []
        var nsWindows: [ProjectWindowID: NSWindow] = [:]
    }

    static let harbor = ProjectWindowsFixture.harbor
    static let meadow = ProjectWindowsFixture.meadow

    let fixture: ProjectWindowsFixture
    let board: SessionsBoardViewModel
    let source: FakeMenuBarSessionSource
    let recorder: Recorder
    /// Harbor's window, then meadow's.
    let windows: [NSWindow]
    /// Harbor's terminal view, then meadow's.
    let terminals: [NSView]
    /// Where harbor's window placed the card.
    let cardFrame: PopupCardFrameProbe

    var harbor: WorkspaceViewModel? {
        fixture.workspace(Self.harbor)
    }

    static func make() async throws -> SessionsBoardHost {
        let views = [FocusableView(), FocusableView()]
        let sessions = [FakeTerminalSession(title: "harbor", view: views[0]), .init(title: "meadow", view: views[1])]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let source = FakeMenuBarSessionSource()
        let recorder = Recorder()
        let board = board(fixture: fixture, source: source, recorder: recorder)
        let probe = PopupCardFrameProbe()
        var windows: [NSWindow] = []
        for (index, url) in [Self.harbor, Self.meadow].enumerated() {
            let id = fixture.windows.makeWindow(with: url)
            let window = SnapshotRenderer.window(
                with: ZStack {
                    ProjectWindowView(
                        windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
                    )
                }
                .environment(\.sessionsBoard, board)
                .environment(\.popupCardFrameProbe, index == 0 ? probe : nil),
                appearance: .aqua
            )
            window.makeKeyAndOrderFront(nil)
            recorder.nsWindows[id] = window
            windows.append(window)
            #expect(await Poll.until { fixture.workspace(url)?.terminal.tabs.count == 1 })
            #expect(await Poll.until { window.firstResponder === views[index] }, "\(url.lastPathComponent)'s tab")
        }
        let host = SessionsBoardHost(
            fixture: fixture, board: board, source: source, recorder: recorder, windows: windows, terminals: views,
            cardFrame: probe
        )
        host.bothNeedYou()
        return host
    }

    private static func board(
        fixture: ProjectWindowsFixture, source: FakeMenuBarSessionSource, recorder: Recorder
    ) -> SessionsBoardViewModel {
        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces,
            bringForward: { recorder.nsWindows[$0]?.makeKeyAndOrderFront(nil) }, activateApp: {}
        )
        let routing = SessionsBoardRouting(
            open: { router.open($0) }, review: { recorder.reviewed.append($0) },
            reviewUnavailableReason: { _ in nil }, selectedTab: { nil }
        )
        return SessionsBoardViewModel(source: source, routing: routing, startDetection: {})
    }

    /// Both tabs wait for the user, harbor's for 10 minutes, meadow's for 5: harbor is the oldest.
    func bothNeedYou() {
        source.menuBarProjects = [(Self.harbor, 10), (Self.meadow, 5)].compactMap { url, minutes in
            fact(url, state: .needsAttention, minutes: minutes)
        }
    }

    /// The project's tab as a board fact in `state` since `minutes` ago.
    func fact(_ url: URL, state: TerminalAgentState, minutes: Int) -> MenuBarProjectFacts? {
        guard let tab = fixture.workspace(url)?.terminal.tabs.first else {
            return nil
        }
        let since = ContinuousClock.now.advanced(by: .seconds(-minutes * 60))
        return MenuBarProjectFacts(url: url, name: url.lastPathComponent, branch: "main", agentTabs: [
            MenuBarTabFacts(
                tabID: tab.id, title: "Fix \(url.lastPathComponent)", agent: .claude, agentState: state,
                bellMarked: false, stateSince: since, seenSince: since
            ),
        ])
    }

    /// Opens the card in harbor's window and waits until it has the keyboard (the terminal lost it).
    func openCard() async throws -> SessionsBoardCardViewModel {
        let card = try #require(harbor?.sessionsBoardCard)
        windows[0].makeKeyAndOrderFront(nil)
        card.toggle(rows: board.rows)
        #expect(await Poll.until { windows[0].firstResponder !== terminals[0] }, "the card took the keyboard")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The card's appear animation.
        return card
    }

    /// `shortcut`'s key-down through `NSApp.sendEvent` into `window` (harbor's by default), then a settle.
    func press(_ shortcut: Shortcut, in window: NSWindow? = nil) async throws {
        let event = try RealKeyEvent.keyDown(for: shortcut)
        let target = window ?? windows[0]
        let routed = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: event.modifierFlags, timestamp: event.timestamp,
            windowNumber: target.windowNumber, context: nil, characters: event.characters ?? "",
            charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "", isARepeat: false,
            keyCode: event.keyCode
        ))
        NSApp.sendEvent(routed)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    /// A point inside the card's first row in harbor's window (window coordinates, origin bottom-left): under the
    /// title and its hairline, near the row's leading edge (away from Review). The card has no AppKit view to find it
    /// by, so it is placed from the card's frame (`PopupCardFrameProbe`).
    func firstRowPoint() throws -> NSPoint {
        let frame = try #require(cardFrame.frame, "the card was placed")
        let content = try #require(windows[0].contentView)
        let scale = UITextSize.medium.scale
        let intoRow = scale.length(Layout.sessionsBoardTitleHeight) + Layout.hairlineWidth
            + scale.length(Layout.sessionsBoardListInset) + scale.length(Layout.sessionsBoardRowVerticalPadding)
        let leading = scale.length(Layout.popupRowContentInset) + scale.length(Layout.menuBarMarkColumnWidth)
        return NSPoint(x: frame.minX + leading, y: content.frame.height - (frame.minY + intoRow))
    }

    func close() async {
        for window in windows {
            window.close()
        }
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }
}
