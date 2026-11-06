import SwiftUI

/// Put behind a popup list's scroll content: once the card has settled, moves the scroll view's clip back onto the
/// pixel grid (`PopupScrollOriginSnapView`).
struct PopupScrollOriginSnap: NSViewRepresentable {
    @Environment(\.popupHasSettled) private var hasSettled

    func makeNSView(context _: Context) -> PopupScrollOriginSnapView {
        PopupScrollOriginSnapView()
    }

    func updateNSView(_ view: PopupScrollOriginSnapView, context _: Context) {
        guard hasSettled else {
            return
        }
        // After this update: the animation's last frame and a settled `scrollTo` are applied in the same pass.
        Task { @MainActor in
            view.snapOnce()
        }
    }
}
