import SwiftUI

/// The level-3 popup card (Floating Glass spec §2 "Popups", §3, §4; handoff item 9), shared by Search Everywhere,
/// Quick Open, Recent Files and Go to Line, and by Find in Files at its own size: the `Scrim` token over the window's
/// whole content (the title-bar row included) that dismisses on a click (`QuickOpenScrim`, an AppKit view, so a click
/// in the row is not taken as a window drag), and the card — `quickOpenWidth` wide (narrower in a narrow window,
/// `PopupGeometry`), its top `popupTopFromWindowTop`
/// below the window's top edge, opaque `ContentBackground`, radius `Layout.Radius.popover`, a 1 pt inner
/// `PanelStroke`, the contact shadow (`ChipShadow`, `Elevation.panelContact`) and the popover shadow (`OverlayShadow`,
/// `Elevation.popover`). `content` is the card's inside; `footer` hints, if any, sit in a 34 pt `CardBackground`
/// footer with key caps. With `size` (Find in Files) the card has that size and sits at the window's centre. With
/// `placement` (the branch popup, ADR 0037) it sits where that says, measured from the window's top-leading corner.
/// `scrimCutout`, in the same coordinates, is left undimmed (the branch button's open chip). What a click outside the
/// card does, and when the scrim goes inert, comes from `\.popupScrimBehavior` (UX1-05, UX1-06).
///
/// It appears over `Timing.popupAppear` (scale 0.98 → 1 and fade; fade only with Reduce Motion, `Motion`); the
/// overlay that removes it fades it out (`PopupDismissTransition`).
struct QuickOpenCard<Content: View>: View {
    let accessibilityLabel: String
    var size: CGSize?
    var placement: PopupCardPlacement?
    var scrimCutout: CGRect?
    var footer: [PopupFooterHint] = []
    let dismiss: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.popupCardFrameProbe) private var frameProbe
    @Environment(\.popupScrimBehavior) private var scrimBehavior
    @State private var hasAppeared = false
    @State private var cardFrame = PopupCardFrameHolder()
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
        ZStack(alignment: alignment) {
            scrim
                .allowsHitTesting(false)
                .overlay {
                    QuickOpenScrim(
                        dismiss: dismiss, behavior: scrimBehavior, cardFrame: cardFrame, cutout: scrimCutout
                    )
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            card(width: PopupGeometry.cardWidth(windowWidth: windowContentSize.width, scale: scale))
                .modifier(PopupCardScaleEffect(
                    scale: hasAppeared ? 1 : Motion.popupStartScale(reduceMotion: reduceMotion)
                ))
                .padding(.top, topPadding)
                .padding(.leading, placement?.origin.x ?? 0)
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

    @ViewBuilder private var scrim: some View {
        if let scrimCutout {
            palette.asset(.scrim).mask {
                ScrimCutoutShape(cutout: scrimCutout, cornerRadius: Layout.Radius.crumb)
                    .fill(style: FillStyle(eoFill: true))
            }
        } else {
            palette.asset(.scrim)
        }
    }

    private var alignment: Alignment {
        if placement != nil {
            return .topLeading
        }
        return size == nil ? .top : .center
    }

    private var topPadding: CGFloat {
        if let placement {
            return placement.origin.y
        }
        return size == nil ? Layout.quickOpenTopInset : 0
    }

    private func card(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            content
                .environment(\.popupHasSettled, hasSettled)
            if !footer.isEmpty {
                PopupFooterView(hints: footer)
            }
        }
        .frame(width: placement?.width ?? size?.width ?? width, height: size?.height)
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
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            cardFrame.frame = frame
            frameProbe?.placed(frame)
        }
    }
}
