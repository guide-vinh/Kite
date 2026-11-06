import SwiftUI

/// The project quick switcher's list: each section under its header, scrolled to the selection, at most `maxHeight`
/// tall. A click confirms a row; a recent row's context menu removes it. VoiceOver: `ProjectSwitcherAccessibility`.
struct ProjectSwitcherResults: View {
    let viewModel: ProjectSwitcherViewModel
    let sections: [ProjectSwitcherSection]
    let maxHeight: CGFloat
    @Environment(\.uiScale) private var scale

    var body: some View {
        let selectedID = viewModel.selectedRow?.id
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(sections) { section in
                        ProjectSwitcherSectionHeader(kind: section.kind)
                        ForEach(section.rows) { row in
                            rowView(row, isSelected: row.id == selectedID)
                        }
                    }
                }
                .padding(.vertical, scale.length(Layout.popupRowInset))
            }
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: selectedID) { _, id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private func rowView(_ row: ProjectSwitcherRow, isSelected: Bool) -> some View {
        ProjectSwitcherRowView(row: row, isSelected: isSelected)
            .id(row.id)
            .onTapGesture {
                viewModel.confirm(row)
            }
            .contextMenu {
                if row.isRemovable {
                    Button("recents.remove") {
                        viewModel.remove(row)
                    }
                }
            }
            .projectSwitcherRowAccessibility(row, isSelected: isSelected) {
                viewModel.remove(row)
            }
    }
}
