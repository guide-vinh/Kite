import CoreKit
import SwiftUI

/// The Run segment (step 47, FR-RUN-05…08): one list, Tasks on top (grouped Make / Scripts / Swift, with the refresh
/// button) and the Problems of the latest run below. `List` owns the selection (click, ↑↓, accessibility); Return runs
/// the selected task or opens the selected problem, a double click does the same; each row's accessibility press does
/// what a click does (POL2). The rows, paddings and colours are
/// the Changes list's (`GitChangesListView`). The first appearance detects the tasks; no business logic here.
struct RunPanelView: View {
    @Bindable var viewModel: RunPanelViewModel
    /// The Run tool window's focus: its key focuses the list, Esc returns to the editor.
    let focus: ToolWindowFocus

    @FocusState private var isListFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.uiScale) private var scale

    var body: some View {
        List(selection: $viewModel.selection) {
            RunTasksSection(viewModel: viewModel)
            ForEach(viewModel.sections) { section in
                Section {
                    RunGroupHeaderView(group: section.group)
                        .runHeaderRow()
                    ForEach(section.tasks) { task in
                        taskRow(task)
                    }
                }
            }
            RunProblemsSection(viewModel: viewModel) { row in
                problemRow(row)
            }
        }
        .onKeyPress(.return) {
            guard let selection = viewModel.selection else { return .ignored }
            viewModel.activate(selection)
            return .handled
        }
        .focused($isListFocused)
        .toolWindowFocus(focus, isFocused: $isListFocused)
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, typography.changeRowHeight)
        .environment(\.defaultMinListHeaderHeight, scale.length(Layout.runSectionHeaderHeight))
        .environment(\.sidebarRowSize, .small) // The medium sidebar default is taller than 24 pt.
        .onAppear {
            viewModel.viewAppeared()
        }
    }

    private func taskRow(_ task: ProjectTask) -> some View {
        let id = RunRowID.task(task.id)
        let style = selectionStyle(of: id)
        return SidebarListRow(style: style) {
            RunTaskRowView(
                task: task, showsButton: style == .focused, canRun: viewModel.canRun,
                select: { viewModel.selection = id },
                run: { viewModel.run(task) }
            )
        }
        .takesFirstClick() // UX1-12: the first click on a row in an inactive window selects it.
        .tag(id)
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            viewModel.activate(id)
        })
    }

    private func problemRow(_ row: RunProblemRow) -> some View {
        let id = RunRowID.problem(row.id)
        return SidebarListRow(style: selectionStyle(of: id)) {
            RunProblemRowView(row: row) {
                viewModel.open(row)
            }
        }
        .takesFirstClick()
        .tag(id)
        .simultaneousGesture(TapGesture().onEnded {
            // A click opens the file, as a Find in Files result does; an unresolved row does nothing.
            viewModel.open(row)
        })
    }

    private func selectionStyle(of id: RunRowID) -> RowSelectionStyle {
        RowSelectionStyle(
            isSelected: viewModel.selection == id,
            isListFocused: isListFocused,
            isWindowKey: controlActiveState == .key
        )
    }
}
