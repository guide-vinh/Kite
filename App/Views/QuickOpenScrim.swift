import SwiftUI

/// SwiftUI bridge to `QuickOpenScrimView`: the transparent layer behind a popup card that dismisses it on a click
/// anywhere, the title-bar row included (`dismiss`), as `behavior` says (`\.popupScrimBehavior`, UX1-05, UX1-06).
/// `cardFrame` and `cutout` are from the window content's top-leading corner.
struct QuickOpenScrim: NSViewRepresentable {
    let dismiss: () -> Void
    var behavior = PopupScrimBehavior()
    var cardFrame: PopupCardFrameHolder?
    var cutout: CGRect?

    func makeNSView(context _: Context) -> QuickOpenScrimView {
        let view = QuickOpenScrimView()
        configure(view)
        return view
    }

    func updateNSView(_ view: QuickOpenScrimView, context _: Context) {
        configure(view)
    }

    private func configure(_ view: QuickOpenScrimView) {
        view.onDismiss = dismiss
        view.behavior = behavior
        view.cardFrame = cardFrame
        view.cutout = cutout
    }
}
