import SwiftUI

/// The Quick Open card's chrome, shared by Quick Open, Recent Files and Go to Line: a faint scrim over the window's
/// whole content (the title-bar row included) that dismisses on a click (`QuickOpenScrim`, an AppKit view, so a click
/// in the row is not taken as a window drag), and the card at the top centre with the theme's card background,
/// hairline border and shadow. `content` is the card's inside (the field, then results or a message).
struct QuickOpenCard<Content: View>: View {
    let accessibilityLabel: String
    let dismiss: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack(alignment: .top) {
            palette.label.opacity(Layout.quickOpenScrimOpacity)
                .allowsHitTesting(false)
                .overlay {
                    QuickOpenScrim(dismiss: dismiss)
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            card
                .padding(.top, Layout.quickOpenTopInset)
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(width: Layout.quickOpenWidth)
        .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .shadow(color: .black.opacity(Layout.quickOpenShadowOpacity), radius: Layout.quickOpenShadowRadius)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
    }
}
