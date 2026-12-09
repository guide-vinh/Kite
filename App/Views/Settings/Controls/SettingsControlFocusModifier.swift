import SwiftUI

/// Marks a Settings control that Search Everywhere can find (`SettingsControl`): when Settings navigation asks for it
/// (`SettingsNavigationViewModel.show(_:)`), the control takes keyboard focus — when its tab appears, or at once if the
/// tab is already shown. Without a navigation model in the environment (renders, previews) it does nothing.
struct SettingsControlFocusModifier: ViewModifier {
    /// `nil`: not a Search Everywhere target; the modifier then does nothing.
    let control: SettingsControl?
    @Environment(SettingsNavigationViewModel.self) private var navigation: SettingsNavigationViewModel?
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        if control == nil {
            content
        } else {
            marked(content)
        }
    }

    private func marked(_ content: Content) -> some View {
        content
            .focused($isFocused)
            .onAppear(perform: takeFocusRequest)
            .onChange(of: navigation?.focusRequestCount) {
                takeFocusRequest()
            }
    }

    private func takeFocusRequest() {
        guard let control else {
            return
        }
        if navigation?.takeFocusRequest(for: control) == true {
            // On the next main-actor turn: when the pane first appears, a focus set during `onAppear` is replaced by
            // the window's default focus (the pane's first focusable control, e.g. the first theme swatch).
            Task { @MainActor in
                isFocused = true
            }
        }
    }
}

extension View {
    /// This view is Settings control `control` for Search Everywhere (`SettingsControlFocusModifier`).
    func settingsControl(_ control: SettingsControl?) -> some View {
        modifier(SettingsControlFocusModifier(control: control))
    }
}
