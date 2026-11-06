import SwiftUI

/// What replaces the list in the branch popup's card during a switch (git spec §3, G04): the progress, refused, failed
/// or stash confirmation content. The buttons act through the view model; esc and ↩ reach it through the query field.
struct BranchSwitchCardContent: View {
    let viewModel: BranchPopupViewModel
    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            switch viewModel.flow.phase {
            case let .switching(target, _):
                BranchProgressCard(target: target, changes: viewModel.changeCount, cancel: viewModel.dismiss)
            case let .stashing(target, _):
                BranchProgressCard(target: target, changes: viewModel.changeCount, cancel: nil)
            case let .refused(target, files):
                BranchRefusedCard(
                    target: target, rows: viewModel.conflictRows(files), cancel: viewModel.dismiss,
                    stash: viewModel.requestStash
                )
            case let .failed(target, message, output):
                BranchFailedCard(
                    target: target, message: message, output: output, cancel: viewModel.dismiss, retry: viewModel.retry
                )
            case let .stashKept(target):
                BranchFailedCard(
                    target: target, message: BranchPopupText.stashKept(), output: nil, cancel: viewModel.dismiss,
                    retry: viewModel.retry
                )
            case let .confirmStash(target, _):
                BranchStashConfirmCard(
                    target: target, changes: viewModel.changeCount, cancel: viewModel.dismiss,
                    confirm: viewModel.confirmStash
                )
            case .list, .closed:
                EmptyView()
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
    }
}
