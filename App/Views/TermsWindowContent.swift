import SwiftUI

/// Kite → Terms & Conditions… (TERMS): the terms read-only in a window of their own, with Close (Return or Esc). The
/// window is never restored at the next launch (`NonRestorableWindowMarker`), so the Welcome window always opens first.
struct TermsWindowContent: View {
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        TermsDialog(mode: .readOnly(close: { dismissWindow(id: AppEnvironment.termsWindowID) }))
            .background {
                NonRestorableWindowMarker()
                    .accessibilityHidden(true)
            }
    }
}
