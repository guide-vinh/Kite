import SwiftUI

/// A session row's context over time (G6), after its context bar: `points` (shares of the window, oldest first, at
/// least two, `MenuBarSessionRules.contextHistory`) evenly spaced from left to right on a fixed scale, no context at
/// the bottom and the full window at the top, so the line's end sits where the bar's fill ends. Drawn in the current
/// level's colour (`MenuBarContextLevel`), as the bar is. Hidden from VoiceOver (the row's label says the context).
struct MenuBarContextSparkline: View {
    let points: [Double]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let lineWidth = scale.length(Layout.menuBarContextSparklineLineWidth)
        MenuBarSparklineShape(points: points)
            .stroke(
                palette.asset(MenuBarContextLevel(fraction: points.last ?? 0).fill),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )
            .padding(.vertical, lineWidth / 2)
            .frame(
                width: scale.length(Layout.menuBarContextSparklineWidth),
                height: scale.length(Layout.menuBarContextSparklineHeight)
            )
            .accessibilityHidden(true)
    }
}
