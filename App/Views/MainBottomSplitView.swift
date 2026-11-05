import AppKit
import SwiftUI

/// The workspace's right column: the main area above the resizable bottom panel.
///
/// Backed by an `NSSplitView` (see `WorkspaceSplitCoordinator`); the panel height comes from and goes to `layout`.
/// Both panes are Floating Glass panels in the window's palette; the gutter around the main panel's top row drags the
/// window (`titlebarGeometry`).
/// With `isBottomVisible` false the panel and its divider are hidden and the main area takes the full height.
struct MainBottomSplitView<Main: View, Bottom: View>: NSViewRepresentable {
    let layout: WorkspaceLayoutViewModel
    let isBottomVisible: Bool
    let main: Main
    let bottom: Bottom
    @Environment(\.palette) private var palette
    @Environment(\.titlebarGeometry) private var titlebarGeometry

    func makeCoordinator() -> WorkspaceSplitCoordinator {
        WorkspaceSplitCoordinator(layout: layout)
    }

    func makeNSView(context: Context) -> NSSplitView {
        let splitView = context.coordinator.makeSplitView()
        updateNSView(splitView, context: context)
        return splitView
    }

    func updateNSView(_: NSSplitView, context: Context) {
        context.coordinator.update(main: AnyView(main), bottom: AnyView(bottom))
        context.coordinator.update(palette: palette)
        context.coordinator.update(titleRowHeight: titlebarGeometry.rowHeight)
        context.coordinator.setBottomVisible(isBottomVisible)
    }
}
