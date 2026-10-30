import SwiftUI

/// SwiftUI bridge to `QuickOpenScrimView`: the transparent layer behind Quick Open's card that dismisses it on a click
/// anywhere, the title-bar row included (`dismiss`).
struct QuickOpenScrim: NSViewRepresentable {
    let dismiss: () -> Void

    func makeNSView(context _: Context) -> QuickOpenScrimView {
        let view = QuickOpenScrimView()
        view.onDismiss = dismiss
        return view
    }

    func updateNSView(_ view: QuickOpenScrimView, context _: Context) {
        view.onDismiss = dismiss
    }
}
