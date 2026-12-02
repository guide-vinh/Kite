import SwiftUI

/// The coordinator's introduction sheet (HUBINTRO) in one window: a project window (for its project) or the Welcome
/// window. A view of its own in the window's background, so it shares no view with another dialog. Esc, Cancel or the
/// sheet going away starts and writes nothing (`CoordinatorIntroViewModel.cancel()`).
struct CoordinatorIntroDialogs: View {
    let intro: CoordinatorIntroViewModel
    let window: CoordinatorIntroRequest.Window

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .sheet(item: sheetBinding) { request in
                CoordinatorIntroSheet(
                    request: request,
                    cancel: intro.cancel,
                    change: { Task { await intro.changeFolder() } },
                    start: { Task { await intro.start() } }
                )
            }
    }

    private var sheetBinding: Binding<CoordinatorIntroRequest?> {
        Binding(
            get: {
                guard let request = intro.request, request.window == window else {
                    return nil
                }
                return request
            },
            set: { newValue in
                if newValue == nil, intro.request?.window == window {
                    intro.cancel()
                }
            }
        )
    }
}
