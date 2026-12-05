import SwiftUI

/// The Problems header of the Run segment: its problem count and Stop while the latest run runs, Run Again once it
/// ended (AUDIT3 RN6). The List's section header is an NSOutlineView group row whose accessibility label SwiftUI kept
/// from the state before (no Stop while running, no Run Again after, live run 2026-12-05) although the pixels changed;
/// the header is a new element for each state (`identity`), so assistive apps read the state shown.
struct RunProblemsHeader: View {
    let viewModel: RunPanelViewModel

    var body: some View {
        RunSectionHeaderView(
            title: Text("run.problems.title", tableName: "Run"),
            count: viewModel.latestRun?.problems?.rows.count,
            button: viewModel.canStop ? stop : runAgain
        )
        .id(identity) // A new state is a new element, so its accessibility label is never the previous state's.
    }

    /// What the header shows: the run, whether it can stop, its problem count.
    private var identity: String {
        let run = viewModel.latestRun
        return "\(run?.id.uuidString ?? "-") \(viewModel.canStop) \(run?.problems?.rows.count ?? -1)"
    }

    /// While the latest run runs: Control-C in its tab.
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
