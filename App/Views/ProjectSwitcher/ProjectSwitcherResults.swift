import SwiftUI

/// The project quick switcher's list: each section under its header, scrolled to the selection, at most as tall as
/// the window leaves room for (`PopupGeometry`). A click confirms a row; a recent row's context menu removes it.
/// VoiceOver: `ProjectSwitcherAccessibility`.
struct ProjectSwitcherResults: View {
    let viewModel: ProjectSwitcherViewModel
    let sections: [ProjectSwitcherSection]
    @Environment(\.uiScale) private var scale
    @Environment(\.popupContentHeight) private var contentHeight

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
            .frame(maxHeight: listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .popupSelectionScroll(following: selectedID) { id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    /// Quick Open's budget, or the room the window leaves under the field and above the footer.
    private var listMaxHeight: CGFloat {
        PopupGeometry.listMaxHeight(
            contentHeight: contentHeight, fixedHeight: PopupGeometry.fixedHeight(scale: scale), scale: scale
        )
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
