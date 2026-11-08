import SwiftUI

/// Puts the popup card's "appear animation finished" state in the view tree (`PopupSettledMarkerView`).
struct PopupSettledMarker: NSViewRepresentable {
    let hasSettled: Bool

    func makeNSView(context _: Context) -> PopupSettledMarkerView {
        PopupSettledMarkerView()
    }

    func updateNSView(_ view: PopupSettledMarkerView, context _: Context) {
        view.hasSettled = hasSettled
    }
}
