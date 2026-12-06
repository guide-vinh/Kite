import AppKit
import SwiftUI

/// The AppKit side of `WorkspaceSplitView`: Kite's own `sidebar | (main / bottom)` split views
/// (`WorkspaceColumnsCoordinator`, `WorkspaceSplitCoordinator`). The sidebar's pane is a clear `NSHostingView`, so the
/// window's one shell (`ShellGlassBackground`) shows through it; the main and bottom panes are Floating Glass panels in
/// the window's palette, and the gutter around the main panel's top row drags the window (`titlebarGeometry`).
struct WorkspaceColumnsView<Sidebar: View, Main: View, Bottom: View>: NSViewRepresentable {
    let layout: WorkspaceLayoutViewModel
    let isSidebarVisible: Bool
    let isBottomVisible: Bool
    /// `false` while the terminal is maximized: the bottom panel takes the main area's whole height.
    let isMainVisible: Bool
    /// A double click on the main / bottom divider (Maximize Terminal's toggle).
    let onDividerDoubleClick: @MainActor () -> Void
    let sidebar: Sidebar
    let main: Main
    let bottom: Bottom
    @Environment(\.palette) private var palette
    @Environment(\.titlebarGeometry) private var titlebarGeometry
    @Environment(\.uiScale) private var scale

    func makeCoordinator() -> WorkspaceColumnsCoordinator {
        WorkspaceColumnsCoordinator(layout: layout)
    }

    func makeNSView(context: Context) -> NSSplitView {
        let splitView = context.coordinator.makeSplitView()
        updateNSView(splitView, context: context)
        return splitView
    }

    /// Takes the size SwiftUI proposes: the split view fills the workspace's area. Without it SwiftUI measured the
    /// split view with Auto Layout (`fittingSize`), loading the constraints of every pane's views into a fitting engine
    /// on each layout of the window (BOARDCLICK: a board row's jump to its terminal, A8).
    func sizeThatFits(_ proposal: ProposedViewSize, nsView _: NSSplitView, context _: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func updateNSView(_: NSSplitView, context: Context) {
        let columns = context.coordinator
        columns.update(sidebar: AnyView(sidebar))
        columns.update(titleRowHeight: titlebarGeometry.rowHeight)
        columns.mainBottom.update(main: AnyView(main), bottom: AnyView(bottom))
        columns.mainBottom.update(palette: palette)
        columns.mainBottom.update(titleRowHeight: titlebarGeometry.rowHeight)
        columns.mainBottom.update(scale: scale)
        columns.update(scale: scale)
        columns.mainBottom.onDividerDoubleClick = onDividerDoubleClick
        columns.mainBottom.setBottomVisible(isBottomVisible)
        columns.mainBottom.setMainVisible(isMainVisible)
        columns.setSidebarVisible(isSidebarVisible)
    }
}
