import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// A hosted project window (`ProjectWindowContent`, light) for the main column's top row tests, optionally with one
/// Swift file open and with extra content layered over the window (an overlay, as a later Quick Open field would be).
@MainActor
struct TopRowHarness {
    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let swiftFile = app.appending(path: "WordCounter.swift", directoryHint: .notDirectory)

    let project: SnapshotProject
    let workspace: WorkspaceViewModel
    let window: NSWindow

    /// `titleRemoval` forces a branch of the toolbar-title removal (default: this system's).
    static func make(
        opensFile: Bool, overlay: AnyView? = nil, titleRemoval: ToolbarTitleRemoval = .current
    ) async throws -> TopRowHarness {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let infos = [swiftFile: FileInfo(url: swiftFile, isDirectory: false, size: size, modificationDate: nil)]
        let status = GitStatusFactory.status(root: SnapshotProject.root)
        let project = SnapshotProject(gitResult: .success(status), extraInfos: infos)
        await project.fixture.lister.setChildren([FileNodeFactory.file("WordCounter.swift", in: app)], of: app)
        let workspace = try #require(await project.open())
        let content = ProjectWindowContent(viewModel: workspace)
            .overlay(alignment: .topTrailing) { overlay }
            .environment(\.toolbarTitleRemoval, titleRemoval)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        if opensFile {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: swiftFile, fingerprint: FakeTextFileService.fingerprint(1)
            )
            await workspace.select(swiftFile).value
            #expect(await Poll.until { EditorTopProbe.textView(in: window) != nil })
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            window.layoutIfNeeded()
        }
        return TopRowHarness(project: project, workspace: workspace, window: window)
    }

    func close() async {
        await project.close()
        window.close()
    }

    /// The editor's scroll view frame in window coordinates (the main column's left edge and width).
    func editorFrame() throws -> NSRect {
        let scrollView = try #require(EditorTopProbe.textView(in: window)?.enclosingScrollView)
        return scrollView.convert(scrollView.bounds, to: nil)
    }

    /// The views of type `T` in the window and their frames in window coordinates.
    func views<T: NSView>(of _: T.Type) -> [(view: T, frame: NSRect)] {
        var found: [(T, NSRect)] = []
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T {
                found.append((match, match.convert(match.bounds, to: nil)))
            }
            pending += view.subviews
        }
        return found
    }

    /// The first view of type `T` in `window`'s content (breadth first).
    static func firstView<T: NSView>(of _: T.Type, in window: NSWindow) -> T? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T {
                return match
            }
            pending += view.subviews
        }
        return nil
    }

    /// Presents Quick Open as the user gets it (Go to File: Search Everywhere on its Files tab, step 25 round C) and
    /// waits until its field is in the window and laid out.
    func presentQuickOpen() async throws {
        workspace.showSearchEverywhere(.files)
        #expect(workspace.searchEverywhere.isPresented)
        #expect(workspace.quickOpen.isPresented)
        let window = window
        #expect(await Poll.until { Self.firstView(of: FocusOnAppearTextField.self, in: window) != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
    }

    /// Quick Open's scrim view (the click catcher behind its card), `nil` while Quick Open is not shown.
    func quickOpenScrim() -> QuickOpenScrimView? {
        Self.firstView(of: QuickOpenScrimView.self, in: window)
    }

    /// The main column's top-row window-drag views (in its SwiftUI content) and their frames in window coordinates,
    /// rightmost first: the strip right of the tabs (the whole row without tabs), then the ones behind the chips and
    /// the band (TITLEZOOM6). Without the panels' gutter bands (`panelDragBands()`) and the sidebar's row.
    func dragViews() -> [(view: WindowDragView, frame: NSRect)] {
        let panel = views(of: FloatingPanelView.self).first { $0.view.dragBandHeight > 0 }?.view
        let mainLeft = panel.map { $0.convert($0.panelFrame, to: nil).minX } ?? 0
        return views(of: WindowDragView.self)
            .filter { !($0.view.superview is FloatingPanelView) && $0.frame.minX >= mainLeft && $0.frame.width > 0 }
            .sorted { $0.frame.minX > $1.frame.minX }
    }

    /// The floating panels' window-drag bands (the gutter around the main panel's top row) in window coordinates.
    func panelDragBands() -> [(view: WindowDragView, frame: NSRect)] {
        views(of: WindowDragView.self).filter { $0.view.superview is FloatingPanelView }
    }

    /// The main (editor) floating panel's frame in window coordinates (the panel, not its pane with the gutters).
    func mainPanelFrame() throws -> NSRect {
        let panel = try #require(views(of: FloatingPanelView.self).first { $0.view.dragBandHeight > 0 }?.view)
        return panel.convert(panel.panelFrame, to: nil)
    }

    /// A point in the window's top row at window x `x`.
    func topRowPoint(x: CGFloat) throws -> NSPoint {
        let geometry = try #require(TitlebarGeometry(window: window))
        return NSPoint(x: x, y: window.frame.height - geometry.rowHeight / 2)
    }

    /// What the window's real hit test (from its frame view, title-bar area included) returns at window point `point`.
    func hit(at point: NSPoint) -> NSView? {
        let frameView = window.contentView?.superview ?? window.contentView
        return frameView?.hitTest(frameView?.superview?.convert(point, from: nil) ?? point)
    }

    /// Sends a double-click at `point` through the window's normal event path (`NSWindow.sendEvent`: hit test, then
    /// the hit view's `mouseDown`).
    func doubleClick(at point: NSPoint) throws {
        for clickCount in 1 ... 2 {
            try click(at: point, clickCount: clickCount)
        }
    }

    /// Sends one click at `point` through `NSWindow.sendEvent`; its mouse-up is queued first, ending the tracking or
    /// drag loop the mouse-down starts.
    func click(at point: NSPoint, clickCount: Int = 1) throws {
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clickCount,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                window.sendEvent(event)
            }
        }
    }
}
