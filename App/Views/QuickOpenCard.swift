import SwiftUI

/// The level-3 popup card (Floating Glass spec §2 "Popups", §3, §4; handoff item 9), shared by Search Everywhere,
/// Quick Open, Recent Files and Go to Line, and by Find in Files at its own size: the `Scrim` token over the window's
/// whole content (the title-bar row included) that dismisses on a click (`QuickOpenScrim`, an AppKit view, so a click
/// in the row is not taken as a window drag), and the card — `quickOpenWidth` wide (narrower in a narrow window,
/// `PopupGeometry`), its top `popupTopFromWindowTop`
/// below the window's top edge, opaque `ContentBackground`, radius `Layout.Radius.popover`, a 1 pt inner
/// `PanelStroke`, the contact shadow (`ChipShadow`, `Elevation.panelContact`) and the popover shadow (`OverlayShadow`,
/// `Elevation.popover`). `content` is the card's inside; `footer` hints, if any, sit in a 34 pt `CardBackground`
/// footer with key caps. With `size` (Find in Files) the card has that size and sits at the window's centre.
///
/// It appears over `Timing.popupAppear` (scale 0.98 → 1 and fade; fade only with Reduce Motion, `Motion`); the
/// overlay that removes it fades it out (`PopupDismissTransition`).
struct QuickOpenCard<Content: View>: View {
    let accessibilityLabel: String
    var size: CGSize?
    var footer: [PopupFooterHint] = []
    let dismiss: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false
    @State private var hasSettled = false

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
    }

    var body: some View {
        GeometryReader { proxy in
            layers(windowContentSize: proxy.size)
        }
    }

    /// The scrim and the card over a window content of `windowContentSize` (the card narrows in a narrow window,
    /// `PopupGeometry.cardWidth`; its lists read the height from `\.popupContentHeight`).
    private func layers(windowContentSize: CGSize) -> some View {
        ZStack(alignment: size == nil ? .top : .center) {
            palette.asset(.scrim)
                .allowsHitTesting(false)
                .overlay {
                    QuickOpenScrim(dismiss: dismiss)
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            card(width: PopupGeometry.cardWidth(windowWidth: windowContentSize.width, scale: scale))
                .modifier(PopupCardScaleEffect(
                    scale: hasAppeared ? 1 : Motion.popupStartScale(reduceMotion: reduceMotion)
                ))
                .padding(.top, size == nil ? Layout.quickOpenTopInset : 0)
        }
        .environment(\.popupContentHeight, windowContentSize.height)
        .opacity(hasAppeared ? 1 : 0)
        .background(PopupSettledMarker(hasSettled: hasSettled))
        .onAppear {
            withAnimation(Motion.popupAppear(reduceMotion: reduceMotion)) {
                hasAppeared = true
            } completion: {
                hasSettled = true
            }
        }
    }

    private func card(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            content
                .environment(\.popupHasSettled, hasSettled)
            if !footer.isEmpty {
                PopupFooterView(hints: footer)
            }
        }
        .frame(width: size?.width ?? width, height: size?.height)
        .clipShape(shape)
        .background {
            // The shadows belong to the card's shape only: on the whole card SwiftUI casts them from each AppKit-backed
            // child (a scroll view) separately, so the rows between two scroll views looked like a raised card.
            shape
                .fill(palette.contentBackground)
                .shadow(
                    color: palette.overlayShadow,
                    radius: Elevation.popover.layerRadius,
                    y: Elevation.popover.offsetY
                )
                .shadow(
                    color: palette.chipShadow,
                    radius: Elevation.panelContact.layerRadius,
                    y: Elevation.panelContact.offsetY
                )
        }
        .overlay {
            shape.strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
    }
}
