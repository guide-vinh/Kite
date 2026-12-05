import SwiftUI

/// The Problems header of the Run segment: its problem count and Stop while the latest run runs, Run Again once it
/// ended (AUDIT3 RN6). It is the section's first row (`sectionHeaderRow()`), not a List section header: a section
/// header is an NSOutlineView group row whose accessibility label kept the state before, and whose accessibility press
/// (VoiceOver's VO-Space on the heading) hid the section's rows.
struct RunProblemsHeader: View {
    let viewModel: RunPanelViewModel

    var body: some View {
        RunSectionHeaderView(
            title: Text("run.problems.title", tableName: "Run"),
            count: viewModel.latestRun?.problems?.rows.count,
            button: viewModel.canStop ? stop : runAgain
        )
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
