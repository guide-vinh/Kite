import SwiftUI

/// The branch popup (git spec §2, §3): Quick Open's card (`QuickOpenCard`), anchored under the branch button. The list
/// and each switch card replace one another inside the one card. The query field stays in place for all of them, hidden
/// when a card replaces the list, so it keeps the keyboard and every card's esc and ↩ reach the view model.
struct BranchPopupOverlay: View {
    let viewModel: BranchPopupViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.keymap) private var keymap
    @Environment(\.projectRail) private var projectRail
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            let placement = placement(in: proxy.size)
            QuickOpenCard(
                accessibilityLabel: accessibilityLabel,
                placement: placement,
                scrimCutout: viewModel.buttonFrame,
                footer: footer,
                dismiss: viewModel.scrimClicked
            ) {
                field
                if viewModel.flow.phase.showsList {
                    BranchPopupListView(viewModel: viewModel, room: listRoom(placement))
                } else {
                    BranchSwitchCardContent(viewModel: viewModel, room: placement.maxHeight)
                }
            }
        }
        .ignoresSafeArea()
        .onChange(of: locale, initial: true) { _, locale in
            viewModel.use(locale: locale)
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var footer: [PopupFooterHint] {
        guard viewModel.flow.phase.showsList else {
            return []
        }
        return PopupFooterHint.branchFooter(keys: viewModel.keys, branches: keymap.shortcut(for: .branches))
    }

    private var accessibilityLabel: String {
        String(localized: "git.branch.placeholder", table: "Git", bundle: bundle, locale: locale)
    }

    private var field: some View {
        let isShown = viewModel.flow.phase.showsList
        return PopupFieldRow(
            symbol: SymbolName.branch, height: Layout.branchPopupFieldHeight, glyph: Typography.branchPopupFieldGlyph
        ) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: accessibilityLabel,
                accessibilityLabel: accessibilityLabel,
                fontSize: Layout.branchPopupFieldFontSize,
                installFocusRestorer: { viewModel.restoreFocus = $0 },
                claimsCommandDelete: true
            )
        }
        .frame(height: isShown ? nil : 0)
        .opacity(isShown ? 1 : 0)
        .clipped()
        .accessibilityHidden(!isShown)
    }

    private func placement(in window: CGSize) -> PopupCardPlacement {
        let rail = projectRail.map { CGFloat($0.columnWidth(at: scale)) } ?? 0
        let geometry = BranchPopupGeometry(
            window: window,
            windowMargin: scale.length(Layout.branchPopupWindowMargin),
            edgeMargin: scale.length(Layout.branchPopupEdgeMargin),
            buttonGap: scale.length(Layout.branchPopupButtonGap),
            fallbackOrigin: CGPoint(
                x: rail + scale.length(Layout.branchPopupFallbackLeading),
                y: scale.length(Layout.branchPopupFallbackTop)
            )
        )
        return geometry.placement(button: viewModel.buttonFrame, preferredWidth: scale.length(preferredWidth))
    }

    private var preferredWidth: ScalableLength {
        switch viewModel.flow.phase {
        case .list, .closed: Layout.branchPopupWidth
        case .switching(_, showsProgress: false), .stashing(_, showsProgress: false): Layout.branchPopupWidth
        case .switching, .stashing: Layout.branchProgressCardWidth
        case .refused, .failed, .stashKept: Layout.branchRefusedCardWidth
        case .confirmStash: Layout.branchStashCardWidth
        }
    }

    /// What the card leaves for the list's content: all of the room but the field and the footer.
    private func listRoom(_ placement: PopupCardPlacement) -> CGFloat {
        placement.maxHeight - PopupGeometry.fixedHeight(scale: scale, field: Layout.branchPopupFieldHeight)
    }
}
