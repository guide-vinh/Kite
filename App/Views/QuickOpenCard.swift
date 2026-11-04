import SwiftUI

/// The Quick Open card's chrome, shared by Quick Open, Recent Files and Go to Line: a faint scrim over the window's
/// whole content (the title-bar row included) that dismisses on a click (`QuickOpenScrim`, an AppKit view, so a click
/// in the row is not taken as a window drag), and the card at the top centre with the theme's card background,
/// hairline border and shadow. `content` is the card's inside (the field, then results or a message). With `size` (the
/// Find in Files popup) the card has that size and sits at the window's centre.
struct QuickOpenCard<Content: View>: View {
    let accessibilityLabel: String
    var size: CGSize?
    let dismiss: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack(alignment: size == nil ? .top : .center) {
            palette.label.opacity(Layout.quickOpenScrimOpacity)
                .allowsHitTesting(false)
                .overlay {
                    QuickOpenScrim(dismiss: dismiss)
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            card
                .padding(.top, size == nil ? Layout.quickOpenTopInset : 0)
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(width: size?.width ?? Layout.quickOpenWidth, height: size?.height)
        .clipShape(RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius))
        .background {
            // The shadow belongs to the card's shape only: on the whole card SwiftUI casts it from each AppKit-backed
            // child (a scroll view) separately, so the rows between two scroll views looked like a raised card.
            RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius)
                .fill(palette.cardBackground)
                .shadow(color: .black.opacity(Layout.quickOpenShadowOpacity), radius: Layout.quickOpenShadowRadius)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Layout.quickOpenCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
    }
}
