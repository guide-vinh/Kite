import AppKit
import SwiftUI

/// The workspace's right column: the main area above the resizable bottom panel.
///
/// Backed by an `NSSplitView` (see `WorkspaceSplitCoordinator`); the panel height comes from and goes to `layout`.
/// Both panes are Floating Glass panels in the window's palette.
struct MainBottomSplitView<Main: View, Bottom: View>: NSViewRepresentable {
    let layout: WorkspaceLayoutViewModel
    let main: Main
    let bottom: Bottom
    @Environment(\.palette) private var palette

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
    }
}
