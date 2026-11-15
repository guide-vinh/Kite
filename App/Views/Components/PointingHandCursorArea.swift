import SwiftUI

/// `PointingHandCursorView` in SwiftUI: put it behind a control to give it the pointing-hand cursor (UX1-13).
struct PointingHandCursorArea: NSViewRepresentable {
    func makeNSView(context _: Context) -> PointingHandCursorView {
        PointingHandCursorView()
    }

    func updateNSView(_: PointingHandCursorView, context _: Context) {}
}
