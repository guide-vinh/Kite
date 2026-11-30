import AppKit
@testable import Kite
import SwiftUI
import Testing

/// LC8, the VoiceOver check of the kept-alive project hosts (UX1-01) in the real `ProjectWindowView` (fakes only):
/// with accessibility on, as an assistive app turns it on, the shown project's rail ("Projects") is reached through
/// its own `projectSlot.host`, before and after a switch to another project and back, and a hidden project's rail is
/// never exposed. The walk goes only through accessibility children, as an assistive app's does (no `subviews`).
@MainActor
@Suite(.serialized)
struct ProjectSlotAccessibilityHostedTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    /// One rail found by the walk, and the slot host it was reached through (`nil`: outside every host).
    private struct ExposedRail {
        let host: NSView?
    }

    @Test func theShownProjectsRailIsExposedThroughItsHostAndAHiddenOneIsNot() async throws {
        LayoutElementCollector.enableAccessibility()
        let fixture = ProjectWindowsFixture()
        let railFixture = ProjectRailFixture(current: harbor, projectCount: 2)
        defer { railFixture.stop() }
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces,
            rail: railFixture.rail
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        #expect(await Poll.until { window.title.contains(harbor.lastPathComponent) })
        try await expectOneRailThroughTheShownHost(in: window, "harbor first")

        for url in [meadow, harbor] {
            fixture.windows.activate(url, in: id)
            #expect(await Poll.until { window.title.contains(url.lastPathComponent) })
            #expect(slotHosts(in: window).count == 2, "both projects stay hosted")
            try await expectOneRailThroughTheShownHost(in: window, "\(url.lastPathComponent) after a switch")
        }
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    /// AXSLOT: an assistive app that connects after the window is drawn. The window's environment says accessibility
    /// is off when the window opens and turns it on later, as the outer graph does on an outside client's first
    /// request (`ax-smoke`). The shown host must then publish the rail without any other change to the window; before
    /// the fix it kept the stale `false` of the environment copy it was made with, and exposed nothing.
    @Test func theRailIsExposedWhenAccessibilityTurnsOnAfterTheWindowOpened() async throws {
        LayoutElementCollector.enableAccessibility()
        let fixture = ProjectWindowsFixture()
        let railFixture = ProjectRailFixture(current: harbor, projectCount: 1)
        defer { railFixture.stop() }
        let id = fixture.windows.makeWindow(with: harbor)
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces,
            rail: railFixture.rail
        )
        let assistive = AssistiveSwitch()
        let window = SnapshotRenderer.window(
            with: LateAccessibilityRoot(assistive: assistive) { view }, appearance: .aqua
        )
        #expect(await Poll.until {
            window.title.contains(harbor.lastPathComponent) && slotHosts(in: window).count == 1
        })
        #expect(exposedRails(in: window).isEmpty, "accessibility is still off: no rail yet")

        assistive.isOn = true
        try await expectOneRailThroughTheShownHost(in: window, "after accessibility turned on")
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    /// Polled whole: right after the window is drawn, its accessibility children can list the host before the host
    /// is in the window's view tree.
    private func expectOneRailThroughTheShownHost(in window: NSWindow, _ step: String) async throws {
        var rails: [ExposedRail] = []
        var shown: [NSView] = []
        let settled = await Poll.until {
            rails = exposedRails(in: window)
            shown = slotHosts(in: window).filter { !$0.isHidden }
            return !rails.isEmpty && shown.count == 1
        }
        #expect(settled, "\(step): the rail is exposed (\(rails.count)) and one host is shown (\(shown.count))")
        #expect(rails.count == 1, "\(step): only the shown project's rail is exposed, found \(rails.count)")
        let host = try #require(rails.first?.host, "\(step): the rail is reached through a slot host")
        #expect(shown.first === host, "\(step): the host is the shown one")
    }

    /// Every slot host in the window's view tree (shown and hidden).
    private func slotHosts(in window: NSWindow) -> [NSView] {
        var found: [NSView] = []
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if view.identifier == ProjectSlotHost.hostIdentifier {
                found.append(view)
            }
            pending += view.subviews
        }
        return found
    }

    /// The rails an assistive app reaches from the window: a walk of accessibility children only.
    private func exposedRails(in window: NSWindow) -> [ExposedRail] {
        let label = String(localized: "projectRail.label", table: "ProjectRail")
        var rails: [ExposedRail] = []
        var visited: Set<ObjectIdentifier> = []
        var pending: [(object: NSObject, host: NSView?)] = (window.accessibilityChildren() ?? [])
            .compactMap { $0 as? NSObject }.map { ($0, nil) }
        while !pending.isEmpty {
            let (object, host) = pending.removeFirst()
            guard visited.insert(ObjectIdentifier(object)).inserted else {
                continue
            }
            if let view = object as? NSView {
                let inner = view.identifier == ProjectSlotHost.hostIdentifier ? view : host
                pending += (view.accessibilityChildren() ?? []).compactMap { $0 as? NSObject }.map { ($0, inner) }
                continue
            }
            if AccessibilityElementFinder.label(of: object) == label {
                rails.append(ExposedRail(host: host))
            }
            pending += AccessibilityNodeInfo(node: object).children.compactMap { $0 as? NSObject }.map { ($0, host) }
        }
        return rails
    }
}
