import SwiftUI

/// What replaces the list in the branch popup's card during a switch (git spec §3, G04): the progress, refused, failed
/// or stash confirmation content. The buttons act through the view model; esc and ↩ reach it through the query field.
/// Each card's list or long text gets what the card's other parts leave of `room`, so its buttons stay in the window.
struct BranchSwitchCardContent: View {
    let viewModel: BranchPopupViewModel
    /// The tallest the card may be (`PopupGeometry.room`).
    let room: CGFloat
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @State private var fit = PopupCardFit()

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            switch viewModel.flow.phase {
            case let .switching(target, _):
                BranchProgressCard(target: target, changes: viewModel.changeCount, cancel: viewModel.dismiss)
            case let .stashing(target, _):
                BranchProgressCard(target: target, changes: viewModel.changeCount, cancel: nil)
            case let .refused(target, files):
                BranchRefusedCard(
                    target: target, rows: viewModel.conflictRows(files), scroll: scroll, cancel: viewModel.dismiss,
                    stash: viewModel.requestStash
                )
            case let .failed(target, failure, output):
                BranchFailedCard(
                    target: target, message: failure.message(locale: locale), output: output, scroll: scroll,
                    cancel: viewModel.dismiss, retry: viewModel.retry
                )
            case let .stashKept(target):
                BranchFailedCard(
                    target: target,
                    message: BranchPopupText.stashKept(bundle: LocalizedBundle.bundle(for: locale), locale: locale),
                    output: nil, scroll: scroll,
                    cancel: viewModel.dismiss, retry: viewModel.retry
                )
            case let .confirmStash(target, _):
                BranchStashConfirmCard(
                    target: target, changes: viewModel.changeCount, scroll: scroll, cancel: viewModel.dismiss,
                    confirm: viewModel.confirmStash
                )
            case .list, .closed:
                EmptyView()
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
        .popupHeightChange { fit.content = $0 }
    }

    private var scroll: BranchCardScroll {
        BranchCardScroll(maxHeight: fit.listMaxHeight(room: room), onHeightChange: { fit.list = $0 })
    }
}
