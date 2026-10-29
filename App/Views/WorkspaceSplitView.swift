import AppKit
import SwiftUI

/// Three resizable panes: sidebar on the left, main area above the bottom panel on the right.
///
/// Backed by nested `NSSplitView`s (see `WorkspaceSplitCoordinator`); sizes come from and go to `layout`.
struct WorkspaceSplitView<Sidebar: View, Main: View, Bottom: View>: NSViewRepresentable {
    let layout: WorkspaceLayoutViewModel
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let main: Main
    @ViewBuilder let bottom: Bottom

    func makeCoordinator() -> WorkspaceSplitCoordinator {
        WorkspaceSplitCoordinator(layout: layout)
    }

    func makeNSView(context: Context) -> NSSplitView {
        let splitView = context.coordinator.makeSplitView()
        updateNSView(splitView, context: context)
        return splitView
    }

    func updateNSView(_: NSSplitView, context: Context) {
        context.coordinator.update(sidebar: AnyView(sidebar), main: AnyView(main), bottom: AnyView(bottom))
    }
}
