import SwiftUI

/// A button that takes the keyboard focus is one accessibility element: a button with its own label (AUDIT3 BASICS
/// follow-up). Without it, with the focus on the Welcome window's buttons or on the selected sidebar chip, the
/// accessibility API reported the hosting group around them as the focused element, so VoiceOver named no control.
struct KeyboardStopAccessibility: ViewModifier {
    /// `nil`: the label combined from the button's own texts (a recent project row: name, folder, branch).
    let label: Text?

    func body(content: Content) -> some View {
        let element = content
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        if let label {
            element.accessibilityLabel(label)
        } else {
            element
        }
    }
}

extension View {
    /// This focusable button is one labelled button element (`KeyboardStopAccessibility`).
    func keyboardStopAccessibility(label: Text? = nil) -> some View {
        modifier(KeyboardStopAccessibility(label: label))
    }
}
