import AppKit
import SwiftUI

/// Hides the divider of the `NSSplitView` that holds this view (`SplitDividerHidingView`). Placed in the sidebar
/// column of `WorkspaceSplitView`, so the sidebar | main edge is the shell, not a system grey line.
struct SplitDividerHider: NSViewRepresentable {
    func makeNSView(context _: Context) -> SplitDividerHidingView {
        SplitDividerHidingView()
    }

    func updateNSView(_: SplitDividerHidingView, context _: Context) {}
}
