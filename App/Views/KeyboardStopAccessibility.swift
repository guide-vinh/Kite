import SwiftUI

/// A button that takes the keyboard focus as one labelled accessibility element (AUDIT3 BASICS follow-up). With the
/// focus on the Welcome window's buttons or on the selected sidebar chip, the accessibility API reported the hosting
/// group around them as the focused element, so VoiceOver named no control. As Settings' controls do
/// (`SettingsFocusStop`), the keyboard stop is a focusable wrapper that is the element: the button trait, its label,
/// the button inside it (no stop of its own) for the pointer; Space and Return run `action`, as on a button.
struct KeyboardStopAccessibility: ViewModifier {
    /// `nil`: the label combined from the button's own texts (a recent project row: name, folder, branch).
    let label: Text?
    let action: () -> Void

    func body(content: Content) -> some View {
        let stop = content
            .focusable(false)
            .focusable()
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
            .onKeyPress(keys: [.space, .return]) { _ in
                action()
                return .handled
            }
        if let label {
            stop.accessibilityLabel(label)
        } else {
            stop
        }
    }
}

extension View {
    /// This button is one labelled keyboard stop (`KeyboardStopAccessibility`) that runs `action`.
    func keyboardStopAccessibility(label: Text? = nil, action: @escaping () -> Void) -> some View {
        modifier(KeyboardStopAccessibility(label: label, action: action))
    }
}
