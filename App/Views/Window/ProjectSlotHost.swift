import AppKit
import SwiftUI

/// Hosts one kept-alive project's `ProjectWindowContent` in an `NSHostingView` of its own, whose `isHidden` follows
/// whether the project is shown (UX1-01 fix round). A hidden AppKit view takes no click, no scroll, no key equivalent
/// and has no cursor rect, tracking area or tooltip in effect, so nothing of an invisible project (the editor's I-beam,
/// the terminal's pointer tracking, a row's tooltip) reaches the shown one; and a switch only flips one flag per
/// project instead of SwiftUI updating every platform view under an opacity change.
///
/// The hosted content gets this view's whole environment (`\.self`), as if it were drawn in place. Before the host
/// hides, it takes the keyboard from its own views (`makeFirstResponder(nil)`): left to AppKit, hiding the first
/// responder's ancestor walks the key view loop during this update (see `TerminalHostContainerView.releaseFocus()`).
struct ProjectSlotHost: NSViewRepresentable {
    /// The host's identifier: a view finds its own project's host by it (`CommitTextView`, review A m6).
    static let hostIdentifier = NSUserInterfaceItemIdentifier("projectSlot.host")

    let workspace: WorkspaceViewModel
    let isShown: Bool

    func makeNSView(context: Context) -> NSHostingView<AnyView> {
        let host = NSHostingView(rootView: content(in: context.environment))
        host.identifier = Self.hostIdentifier
        host.sizingOptions = [] // Sized by SwiftUI's proposal (the window's content area), not by its content.
        host.isHidden = !isShown
        return host
    }

    func updateNSView(_ host: NSHostingView<AnyView>, context: Context) {
        host.rootView = content(in: context.environment)
        let hides = !isShown
        guard host.isHidden != hides else {
            return
        }
        if hides, let window = host.window, let responder = window.firstResponder as? NSView,
           responder.isDescendant(of: host)
        {
            window.makeFirstResponder(nil)
        }
        host.isHidden = hides
    }

    private func content(in environment: EnvironmentValues) -> AnyView {
        AnyView(
            ProjectWindowContent(viewModel: workspace, standsAlone: false)
                .environment(\.self, environment)
        )
    }
}
