import SwiftUI

/// The pill's quiet "working" mark (step 50 A3): a thin ring around the leading mark in `SecondaryLabel`. With a
/// percentage (OSC 9;4) it draws that share of the ring, still; without one a 70 % arc turns slowly, standing still
/// with Reduce Motion (and in renders, whose `\.motionClock` is pinned). An overlay of the mark, so it never widens the
/// pill.
struct TerminalPillWorkingRing: View {
    /// 0…100, or `nil` when unknown (indeterminate).
    let progress: Int?
    /// The ring's diameter (around the sparkle, or the smaller running dot).
    var size: ScalableLength = Layout.terminalPillWorkingRingSize
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.motionClock) private var clock

    var body: some View {
        let paused = reduceMotion || !clock.isLive || progress != nil
        TimelineView(.animation(minimumInterval: Timing.terminalWorkingRingFrameInterval, paused: paused)) { context in
            Circle()
                .trim(from: 0, to: share)
                .stroke(
                    palette.secondaryLabel,
                    style: StrokeStyle(
                        lineWidth: scale.length(Layout.terminalPillWorkingRingLineWidth),
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(degrees(at: context.date)))
        }
        .opacity(Layout.terminalPillWorkingRingOpacity)
        .frame(
            width: scale.length(size),
            height: scale.length(size)
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The drawn share: the percentage, or the indeterminate arc.
    private var share: CGFloat {
        guard let progress else {
            return Layout.terminalPillWorkingArc
        }
        return CGFloat(min(max(Double(progress), 0), Layout.terminalAgentFullProgress) / Layout
            .terminalAgentFullProgress)
    }

    /// From the top (−90°), turning while indeterminate.
    private func degrees(at date: Date) -> Double {
        let start = Layout.terminalPillWorkingRingStartDegrees
        guard progress == nil else {
            return start
        }
        return start + clock.phase(at: date, period: Timing.terminalWorkingRingTurn) * Layout.fullTurnDegrees
    }
}
