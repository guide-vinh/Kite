import SwiftUI

/// Main area: the selected file's details, or the project summary when nothing is selected.
struct WorkspaceMainView: View {
    let viewModel: WorkspaceViewModel

    var body: some View {
        switch viewModel.detail.content {
        case .none:
            ProjectSummaryView(project: viewModel.project, icons: viewModel.icons)
        case let .item(detail):
            FileDetailView(detail: detail, icons: viewModel.icons)
        }
    }
}
