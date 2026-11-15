import SwiftUI

/// The project quick switcher's list: each section under its header, scrolled to the selection, at most as tall as
/// the window leaves room for (`PopupGeometry`), its bottom edge faded so a cut row does not end in a hard half line
/// (UX2-19). A click confirms a row; a recent row's context menu removes it.
/// VoiceOver: `ProjectSwitcherAccessibility`.
struct ProjectSwitcherResults: View {
    let viewModel: ProjectSwitcherViewModel
    let sections: [ProjectSwitcherSection]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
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
            .mask { bottomFade }
            .popupSelectionScroll(following: selectedID) { id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    /// The list's alpha mask: opaque, fading out over the bottom `Layout.projectSwitcherListFadeHeight` (UX2-19).
    private var bottomFade: some View {
        VStack(spacing: 0) {
            Rectangle()
            LinearGradient(colors: [palette.label, palette.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: scale.length(Layout.projectSwitcherListFadeHeight))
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
