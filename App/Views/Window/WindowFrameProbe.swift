import AppKit
import SwiftUI

/// Tells `install` how to ask where this view is in its window, from the window's top-leading corner. An AppKit view,
/// because the sidebar sits in its own `NSHostingView` (`WorkspaceColumnsCoordinator`): a SwiftUI anchor or preference
/// does not cross into `ProjectWindowContent` (ADR 0037). Put it in the measured view's `.background`.
struct WindowFrameProbe: NSViewRepresentable {
    let install: (@escaping @MainActor () -> CGRect?) -> Void

    func makeNSView(context _: Context) -> WindowFrameProbeView {
        let view = WindowFrameProbeView()
        install { [weak view] in
            view?.frameFromWindowTop
        }
        return view
    }

    func updateNSView(_: WindowFrameProbeView, context _: Context) {}
}
