import SwiftUI

/// Marks a Settings control that Search Everywhere can find (`SettingsControl`): when Settings navigation asks for it
/// (`SettingsNavigationViewModel.show(_:)`), the control takes keyboard focus — when its tab appears, or at once if the
/// tab is already shown. Without a navigation model in the environment (renders, previews) it does nothing.
struct SettingsControlFocusModifier: ViewModifier {
    let control: SettingsControl
    @Environment(SettingsNavigationViewModel.self) private var navigation: SettingsNavigationViewModel?
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .onAppear(perform: takeFocusRequest)
            .onChange(of: navigation?.focusRequestCount) {
                takeFocusRequest()
            }
    }

    private func takeFocusRequest() {
        if navigation?.takeFocusRequest(for: control) == true {
            isFocused = true
        }
    }
}

extension View {
    /// This view is Settings control `control` for Search Everywhere (`SettingsControlFocusModifier`).
    func settingsControl(_ control: SettingsControl) -> some View {
        modifier(SettingsControlFocusModifier(control: control))
    }
}
