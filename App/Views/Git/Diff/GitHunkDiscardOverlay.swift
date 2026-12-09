import SwiftUI

/// The hunk discard card (HUNKS), placed and keyed like the file discard card (`GitDiscardOverlay`): a hidden field
/// takes the keyboard, esc and ↩ cancel, and the destructive button is reached only by the pointer or VoiceOver.
struct GitHunkDiscardOverlay: View {
    let viewModel: GitChangesViewModel
    let request: GitHunkDiscardRequest
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            QuickOpenCard(
                accessibilityLabel: request.title(locale: locale),
                placement: placement(in: proxy.size),
                dismiss: viewModel.cancelDiscard
            ) {
                keyField
                GitHunkDiscardCardContent(
                    request: request, cancel: viewModel.cancelDiscard, confirm: viewModel.confirmHunkDiscard
                )
            }
        }
        .ignoresSafeArea()
    }

    private var keyField: some View {
        QuickOpenField(
            viewModel: viewModel,
            placeholder: "",
            accessibilityLabel: request.title(locale: locale),
            installFocusRestorer: { viewModel.restoreFocus = $0 },
            claimsCommandDelete: true
        )
        .frame(height: 0)
        .opacity(0)
        .clipped()
        .accessibilityHidden(true)
    }

    private func placement(in window: CGSize) -> PopupCardPlacement {
        GitDiscardCardGeometry(
            window: window,
            preferredWidth: scale.length(Layout.discardCardWidth),
            top: Layout.popupTopFromWindowTop,
            edgeMargin: scale.length(Layout.branchPopupEdgeMargin)
        ).placement
    }
}
