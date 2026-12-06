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
///
/// `\.self` hands the hosted graph a copy of this view's environment, and that copy replaces the hosted graph's own
/// `accessibilityEnabled`. At launch the copy says `false`; the outer graph turns it `true` only when an assistive app
/// first asks it for its children. SwiftUI calls `updateNSView` again only for the environment keys it read, so
/// `content(in:)` reads that key: without the read the hosted project kept the stale `false` and published no
/// Accessibility children until a window change refreshed the whole environment (AXSLOT, `docs/slp/reports/LC2.md`).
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

    /// Takes the size SwiftUI proposes (the window's content area; the minimum comes from `ProjectWindowSlot`), as
    /// `sizingOptions = []` promises. Without it SwiftUI measured the host with Auto Layout (`fittingSize`), which
    /// loaded the constraints of every view of the project into a fitting engine on each layout of the window: most
    /// of a board row's jump to its terminal (BOARDCLICK, A8 `Limits.attentionJumpBudget`).
    func sizeThatFits(_ proposal: ProposedViewSize, nsView _: NSHostingView<AnyView>, context _: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    private func content(in environment: EnvironmentValues) -> AnyView {
        AnyView(
            ProjectWindowContent(viewModel: workspace, standsAlone: false)
                .environment(\.self, environment)
                .environment(\.accessibilityEnabled, environment.accessibilityEnabled)
        )
    }
}
