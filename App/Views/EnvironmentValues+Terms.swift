import SwiftUI

extension EnvironmentValues {
    /// The app's Terms & Conditions (TERMS), set on the Welcome window; `nil` (renders, tests) shows no launch dialog
    /// and restores without waiting.
    @Entry var terms: TermsViewModel?
}
