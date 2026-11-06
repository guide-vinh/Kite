import SwiftUI

/// Sets the font of `token` at the environment's UI text size (`\.uiScale`).
struct UIFontModifier: ViewModifier {
    let token: FontToken
    @Environment(\.uiScale) private var scale

    func body(content: Content) -> some View {
        content.font(scale.font(token))
    }
}

extension View {
    /// The font of `token` at the chosen UI text size (see `UIFontModifier`).
    func uiFont(_ token: FontToken) -> some View {
        modifier(UIFontModifier(token: token))
    }
}
