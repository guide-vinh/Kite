import SwiftUI

/// The spinner on the commit button: an arc in the button's own text colour. The system spinner cannot be used here: it
/// ignores a tint and a colour scheme at this size, and stays dim on the accent fill. Still under Reduce Motion, where
/// "Committing…" says it all. Its angle comes from `\.motionClock` (the wall clock, unless a render pins it).
struct CommitSpinnerView: View {
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.motionClock) private var clock

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !clock.isLive)) { context in
            Circle()
                .trim(from: 0, to: Layout.commitSpinnerArc)
                .stroke(style: StrokeStyle(lineWidth: scale.length(Layout.commitSpinnerLineWidth), lineCap: .round))
                .rotationEffect(.degrees(degrees(at: context.date)))
        }
        .frame(width: scale.length(Layout.commitSpinnerSize), height: scale.length(Layout.commitSpinnerSize))
        .accessibilityHidden(true)
    }

    private func degrees(at date: Date) -> Double {
        clock.phase(at: date, period: Timing.commitSpinnerTurn) * Layout.fullTurnDegrees
    }
}
