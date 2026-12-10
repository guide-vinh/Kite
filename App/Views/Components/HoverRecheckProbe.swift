import SwiftUI

/// `HoverRecheckView` in SwiftUI: rechecks the hover when `token` changes (the strip's tabs or the list's rows did) and
/// hands the answer to `onResult`.
struct HoverRecheckProbe: NSViewRepresentable {
    let token: HoverRecheckToken
    let onResult: @MainActor (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(token: token)
    }

    func makeNSView(context _: Context) -> HoverRecheckView {
        let view = HoverRecheckView()
        view.onResult = onResult
        return view
    }

    func updateNSView(_ view: HoverRecheckView, context: Context) {
        view.onResult = onResult
        guard context.coordinator.token != token else {
            return
        }
        context.coordinator.token = token
        view.recheck(after: .seconds(Timing.chipMove)) // The tabs' and rows' move lasts as long as the chip's.
    }

    /// The token last seen.
    final class Coordinator {
        var token: HoverRecheckToken

        init(token: HoverRecheckToken) {
            self.token = token
        }
    }
}
