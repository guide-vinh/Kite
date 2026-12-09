import SwiftUI

/// The Terms & Conditions at launch (TERMS), as the Welcome window's sheet while `TermsViewModel.needsAcceptance`: a
/// view of its own in the window's background, so it shares no view with another dialog. It cannot be dismissed
/// without an answer: Accept stores the acceptance, Quit Kite (or Esc) quits.
struct TermsLaunchDialog: View {
    let terms: TermsViewModel

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .sheet(isPresented: isPresented) {
                TermsDialog(mode: .launch(accept: terms.accept, quit: terms.quit))
                    .interactiveDismissDisabled()
            }
    }

    /// Shown while the terms need accepting; only Accept (or quitting) ends it, so a dismissal sets nothing.
    private var isPresented: Binding<Bool> {
        Binding(get: { terms.needsAcceptance }, set: { _ in })
    }
}
