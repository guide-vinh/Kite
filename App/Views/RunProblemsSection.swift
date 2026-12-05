import SwiftUI

/// The Run segment's Problems of the latest run (step 47, FR-RUN-06…08): the header (its problem count and Run Again,
/// or Stop while the run runs),
/// a summary row (the task's name, the run's state, error and warning counts, "N more not shown"), then the notice
/// without shell integration with Read Output, the reading state, "no problems", or the problem rows. Before the first
/// run it says what will show here.
struct RunProblemsSection<Row: View>: View {
    let viewModel: RunPanelViewModel
    @ViewBuilder let row: (RunProblemRow) -> Row
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            if let record = viewModel.latestRun {
                RunNoteRow(text: Text(verbatim: RunText.summary(
                    of: record, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                )))
                content(of: record)
            } else {
                RunNoteRow(text: Text("run.problems.noRun", tableName: "Run"))
            }
        } header: {
            RunSectionHeaderView(
                title: Text("run.problems.title", tableName: "Run"),
                count: viewModel.latestRun?.problems?.rows.count,
                button: viewModel.canStop ? stop : runAgain
            )
        }
    }

    @ViewBuilder private func content(of record: RunRecord) -> some View {
        if record.needsShellIntegration, record.problems == nil, !record.isReadingOutput {
            RunNoteRow(
                text: Text("run.problems.needsIntegration", tableName: "Run"),
                systemImage: SymbolName.runNeedsIntegration,
                action: LabeledAction(title: Text("run.problems.readOutput", tableName: "Run")) {
                    Task { await viewModel.readOutput() }
                }
            )
        } else if record.isReadingOutput {
            RunNoteRow(text: Text("run.problems.reading", tableName: "Run"), showsSpinner: true)
        } else if let problems = record.problems {
            if problems.rows.isEmpty {
                RunNoteRow(text: Text("run.problems.none", tableName: "Run"))
            }
            ForEach(problems.rows) { problem in
                row(problem)
            }
        }
    }

    /// While the latest run runs (AUDIT3 RN6): Control-C in its tab.
    private var stop: RunHeaderButton {
        RunHeaderButton(title: Text("run.problems.stop", tableName: "Run"), systemImage: SymbolName.runStop) {
            viewModel.stop()
        }
    }

    private var runAgain: RunHeaderButton? {
        guard viewModel.latestRun != nil else { return nil }
        return RunHeaderButton(
            title: Text("run.problems.runAgain", tableName: "Run"),
            systemImage: SymbolName.runRefresh,
            isEnabled: viewModel.canRun
        ) {
            Task { await viewModel.runAgain() }
        }
    }
}
