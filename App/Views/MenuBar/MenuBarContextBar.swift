import SwiftUI

/// The thin bar before a row's context text (step 52): how much of the model's window is in use, on a
/// separator-coloured track, in the accent, then amber and red as the window fills (`MenuBarContextLevel`). Only drawn
/// when the window is known and not exceeded. Hidden from VoiceOver (the row's label says it).
struct MenuBarContextBar: View {
    let fraction: Double
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let width = scale.length(Layout.menuBarContextBarWidth)
        let height = scale.length(Layout.menuBarContextBarHeight)
        Capsule()
            .fill(palette.separator)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(palette.asset(MenuBarContextLevel(fraction: fraction).fill))
                    .frame(width: width * min(1, max(0, fraction)))
            }
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}
