import SwiftUI

/// Main area: the editor for an open text file; otherwise the selection's Get Info (with a notice when a file is
/// not shown in the editor: binary, too large, not found), or the project summary when nothing is selected.
struct WorkspaceMainView: View {
    let viewModel: WorkspaceViewModel

    @Environment(\.palette) private var palette

    var body: some View {
        if let document = viewModel.editor.document {
            EditorPaneView(
                document: document,
                editor: viewModel.editor,
                detail: viewModel.detail.content,
                icons: viewModel.icons
            )
        } else if let notice = viewModel.editor.notice {
            VStack(spacing: 0) {
                BannerView(style: .notice(palette), message: Text(verbatim: notice.message()))
                details
            }
        } else {
            details
        }
    }

    @ViewBuilder private var details: some View {
        switch viewModel.detail.content {
        case .none:
            if viewModel.editor.notice == nil {
                ProjectSummaryView(project: viewModel.project, icons: viewModel.icons)
            } else {
                Spacer() // A missing file: the notice only.
            }
        case let .item(detail):
            FileDetailView(detail: detail, icons: viewModel.icons)
        }
    }
}
