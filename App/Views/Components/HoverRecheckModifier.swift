import SwiftUI

/// Keeps `isHovered` true to where the pointer is after the enclosing strip or list changes under a still pointer
/// (UX1-08, `HoverRecheckView`); `onHover` keeps following pointer movement as before.
struct HoverRecheckModifier: ViewModifier {
    @Binding var isHovered: Bool
    @Environment(\.hoverRecheckToken) private var token

    func body(content: Content) -> some View {
        content.background {
            HoverRecheckProbe(token: token) { inside in
                if isHovered != inside {
                    withAnimation(Motion.hover(isHovering: inside)) {
                        isHovered = inside
                    }
                }
            }
        }
    }
}

extension View {
    /// Re-evaluates `isHovered` from the pointer's location when `\.hoverRecheckToken` changes.
    func rechecksHover(_ isHovered: Binding<Bool>) -> some View {
        modifier(HoverRecheckModifier(isHovered: isHovered))
    }
}
