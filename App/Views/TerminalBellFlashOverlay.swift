import SwiftUI

/// The bell's flash on a terminal pill: one accent wash per new `generation`, rising then fading once (Q10). A later
/// change restarts it; nothing repeats on its own. The state model rate-limits `generation` and never bumps it with
/// Reduce Motion, so the view has no motion rule of its own.
struct TerminalBellFlashOverlay: View {
    let generation: Int
    /// Snapshots only: draws a flash that already happened at its peak.
    let freezesAtPeak: Bool

    @Environment(\.palette) private var palette

    var body: some View {
        Group {
            if freezesAtPeak, generation > 0 {
                wash.opacity(Layout.terminalBellFlashPeakOpacity)
            } else {
                wash.keyframeAnimator(initialValue: Layout.hiddenOpacity, trigger: generation) { content, value in
                    content.opacity(value)
                } keyframes: { _ in
                    CubicKeyframe(Layout.terminalBellFlashPeakOpacity, duration: Timing.terminalBellFlashRise)
                    CubicKeyframe(Layout.hiddenOpacity, duration: Timing.terminalBellFlashFall)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var wash: some View {
        RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
            .fill(palette.accent)
    }
}
