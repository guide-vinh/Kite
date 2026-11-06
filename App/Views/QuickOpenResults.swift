import SwiftUI

/// Quick Open's and Recent Files' rows: at most Quick Open's budget high, or as high as the window leaves room for
/// under the field and above the footer (`PopupGeometry`, read from the card's `\.popupContentHeight`), scrolled to
/// the selection. A click confirms a row.
struct QuickOpenResults: View {
    let viewModel: QuickOpenViewModel
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.popupContentHeight) private var contentHeight

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.rows.enumerated()), id: \.element.id) { index, row in
                        QuickOpenRowView(row: row, isSelected: index == viewModel.selectedIndex, icons: icons)
                            .id(row.id)
                            .onTapGesture {
                                viewModel.confirm(row)
                            }
                    }
                }
                .padding(.vertical, scale.length(Layout.popupRowInset))
            }
            .frame(maxHeight: listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .popupSelectionScroll(following: viewModel.selectedIndex) { index in
                if viewModel.rows.indices.contains(index) {
                    proxy.scrollTo(viewModel.rows[index].id)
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
}
