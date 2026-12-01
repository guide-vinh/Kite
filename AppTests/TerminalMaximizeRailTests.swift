import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// Maximize Terminal keeps the project rail (MAX-rail, PO option A), in the real project window with an expanded rail:
/// maximized, the rail is drawn collapsed before the terminal while the app-wide expanded setting is left alone; the
/// keyboard stays in the terminal; one real click on another project's tile switches on that first click; restoring
/// brings the expanded rail back. Clicks go through `NSApp.sendEvent`, as in `ProjectRailHoverClickTests`.
@MainActor
@Suite(.serialized)
struct TerminalMaximizeRailTests {
    private static let others = ["maple-web", "SwiftTerm"].map {
        URL(filePath: "/projects/\($0)", directoryHint: .isDirectory)
    }

    /// Allowed difference between frames (pixel rounding).
    private let tolerance: CGFloat = 1
    private let scale = EnvironmentValues().uiScale
    private let switcher = FakeProjectWindowSwitcher()
    private let settings = FakeSettingsStore()

    private func makeRail(current: URL) -> ProjectRailViewModel {
        settings.set(true, for: AppSettings.projectRailIsExpanded)
        return ProjectRailViewModel(
            source: FakeProjectRailSource([current] + Self.others), switcher: switcher, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: settings,
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "TerminalMaximizeRailTests"),
            sleep: { try await FakeSleeper().sleep($0) } // Holds the badge poll; the tests do not need it.
        )
    }

    /// The shown project's main split view (main over bottom panel), in window coordinates.
    private func mainSplitFrame(in window: NSWindow) -> NSRect? {
        window.layoutIfNeeded()
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let split = view as? LayoutNotifyingSplitView, !split.isHiddenOrHasHiddenAncestor {
                return split.convert(split.bounds, to: nil)
            }
            pending += view.subviews
        }
        return nil
    }

    /// The centre of project tile `index` of the collapsed rail, in window coordinates: under the title row and the
    /// coordinator tile (step 52), from the rail's own layout constants.
    private func collapsedTileCentre(_ index: Int, in host: ToolWindowsWindow) -> NSPoint {
        let rows = ProjectRailDropTarget.rowFrames(
            count: Self.others.count + 1, top: scale.length(Layout.projectRailTopPadding),
            rowHeight: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileHeight),
            gap: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileGap)
        )
        let top = host.topRowHeight + ProjectRailCoordinatorTile.height(at: scale, isExpanded: false)
        let row = rows[index].offsetBy(dx: 0, dy: top)
        return NSPoint(x: scale.length(Layout.projectRailWidth) / 2, y: host.contentBounds.height - row.midY)
    }

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
            pressure: type == .leftMouseDown ? 1 : 0
        ))
    }

    @Test func theMaximizedTerminalKeepsTheRailCollapsedAndItsTilesSwitchOnTheFirstClick() async throws {
        var rail: ProjectRailViewModel?
        let host = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: FocusableView())]
        ) { content in
            let made = makeRail(current: content.viewModel.project.url)
            rail = made
            return AnyView(content.environment(\.projectRail, made))
        }
        let projectRail = try #require(rail)
        host.window.orderFront(nil)
        let expanded = CGFloat(projectRail.columnWidth(at: scale))
        let collapsed = Layout.projectRailCollapsedWidth(at: scale)
        #expect(await Poll.until { (mainSplitFrame(in: host.window)?.minX ?? 0) >= expanded - tolerance })
        #expect(await Poll.until { host.workspace.terminal.selectedTab?.hostedView != nil }, "the terminal tab opened")

        host.workspace.toggleTerminalMaximized()
        let terminalView = try #require(host.workspace.terminal.selectedTab?.hostedView)
        let startsAfterCollapsedRail = await Poll.until {
            guard let split = mainSplitFrame(in: host.window) else {
                return false
            }
            return split.minX >= collapsed - tolerance && split.minX < expanded - tolerance
        }
        #expect(startsAfterCollapsedRail, "maximized: \(String(describing: mainSplitFrame(in: host.window)))")
        #expect(projectRail.isExpanded, "the app-wide setting is left alone")
        #expect(settings.value(for: AppSettings.projectRailIsExpanded))
        #expect(await Poll.until { host.window.firstResponder === terminalView }, "the keyboard stays in the terminal")

        let tile = collapsedTileCentre(1, in: host)
        try NSApp.sendEvent(mouseEvent(.leftMouseDown, at: tile, in: host.window))
        try NSApp.sendEvent(mouseEvent(.leftMouseUp, at: tile, in: host.window))
        await Task.yield() // One run-loop turn.
        #expect(
            switcher.switches == [.init(target: Self.others[0], source: host.workspace.project.url)],
            "one click on the collapsed tile switches"
        )

        host.workspace.toggleTerminalMaximized()
        let restored = await Poll.until { (mainSplitFrame(in: host.window)?.minX ?? 0) >= expanded - tolerance }
        #expect(restored, "restored: the expanded rail is back")
        await host.close()
    }
}
