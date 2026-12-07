import SwiftUI

/// A session row's near-the-window warning (G6): a triangle glyph and "Context nearly full", in the context level's
/// colour (`MenuBarContextLevel`: amber, then red), so it reads by shape and word, not by colour alone. Never
/// truncates. VoiceOver reads it in the row's label ("context nearly full", `MenuBarRowAccessibility`); on its own,
/// the glyph is hidden and the text carries the same words.
struct MenuBarNearWindowLabel: View {
    let fraction: Double
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        HStack(spacing: scale.length(Layout.menuBarNearWindowGlyphGap)) {
            Image(systemName: SymbolName.menuBarNearWindow)
                .accessibilityHidden(true)
            Text(verbatim: MenuBarRowText.nearWindow(bundle: bundle, locale: locale))
        }
        .uiFont(Typography.menuBarNearWindow)
        .foregroundStyle(palette.asset(MenuBarContextLevel(fraction: fraction).fill))
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: MenuBarRowAccessibility.nearWindow(bundle: bundle, locale: locale)))
    }
}
