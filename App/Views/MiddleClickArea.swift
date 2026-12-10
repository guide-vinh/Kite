import SwiftUI

/// SwiftUI bridge to `MiddleClickCatcherView`: overlay it on a view to run `action` on a middle-button click.
struct MiddleClickArea: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context _: Context) -> MiddleClickCatcherView {
        let view = MiddleClickCatcherView()
        view.onMiddleClick = action
        return view
    }

    func updateNSView(_ view: MiddleClickCatcherView, context _: Context) {
        view.onMiddleClick = action
    }
}
