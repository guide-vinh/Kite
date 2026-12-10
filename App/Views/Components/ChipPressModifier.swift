import SwiftUI

/// Tracks whether the mouse is down on a chip that handles its own clicks (`onTapGesture`, not a `Button`), so it
/// can sink while pressed (`ChipState.pressed`). A zero-distance drag runs alongside the chip's tap gestures and never
/// replaces them. The change animates over `Timing.chipPress`, instantly with Reduce Motion.
struct ChipPressModifier: ViewModifier {
    @Binding var isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    setPressed(true)
                }
                .onEnded { _ in
                    setPressed(false)
                }
        )
    }

    private func setPressed(_ pressed: Bool) {
        guard pressed != isPressed else { return }
        withAnimation(Motion.chipPress(reduceMotion: reduceMotion)) {
            isPressed = pressed
        }
    }
}

extension View {
    /// Sets `isPressed` while the mouse is down on this view (see `ChipPressModifier`).
    func chipPressTracking(_ isPressed: Binding<Bool>) -> some View {
        modifier(ChipPressModifier(isPressed: isPressed))
    }
}
