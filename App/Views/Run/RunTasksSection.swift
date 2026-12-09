import CoreKit
import SwiftUI

/// The Run segment's Tasks header with its refresh button, and the rows that are not tasks (step 47, FR-RUN-05):
/// finding the tasks the first time, the empty state, and each manifest that failed with its readable message (the
/// other manifests' tasks still show in their groups below).
struct RunTasksSection: View {
    let viewModel: RunPanelViewModel
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            header
                .sectionHeaderRow()
            if viewModel.isLoading {
                RunNoteRow(text: Text("run.tasks.loading", tableName: "Run"), showsSpinner: true)
            } else if viewModel.isEmpty {
                RunNoteRow(text: Text("run.tasks.empty", tableName: "Run"), systemImage: SymbolName.notice)
            }
            ForEach(viewModel.failures, id: \.sourcePath) { failure in
                RunNoteRow(
                    text: Text(verbatim: failure.error.message(locale: locale)),
                    systemImage: SymbolName.runSourceFailure,
                    tint: palette.systemRed
                )
            }
        }
    }

    private var header: some View {
        RunSectionHeaderView(
                title: Text("run.tasks.title", tableName: "Run"),
                count: viewModel.detection?.tasks.count,
                button: RunHeaderButton(
                    title: Text("run.tasks.refresh", tableName: "Run"),
                    systemImage: SymbolName.runRefresh,
                    isEnabled: !viewModel.isDetecting
                ) {
                    _ = viewModel.refresh()
                }
            )
    }
}
