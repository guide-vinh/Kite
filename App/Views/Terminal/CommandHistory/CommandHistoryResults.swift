import SwiftUI

/// The Command History card's commands (FR-TERM-21): at most Quick Open's budget high, or the room the card's place
/// leaves (`room`, `CommandHistoryCardGeometry`), scrolled to the selection. A click puts the command at the prompt.
struct CommandHistoryResults: View {
    let viewModel: CommandHistoryViewModel
    let fontName: String?
    /// The room under the card's field and above its footer and the window's bottom margin.
    let room: CGFloat
    @Environment(\.uiScale) private var scale

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.rows.enumerated()), id: \.element.command) { index, entry in
                        CommandHistoryRowView(
                            entry: entry,
                            isSelected: index == viewModel.selectedIndex,
                            fontName: fontName,
                            now: viewModel.now(),
                            calendar: viewModel.calendar
                        )
                        .id(entry.command)
                        .onTapGesture {
                            viewModel.confirm(entry)
                        }
                    }
                }
                .padding(.vertical, scale.length(Layout.popupRowInset))
            }
            .frame(maxHeight: listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .popupSelectionScroll(following: viewModel.selectedIndex) { index in
                if viewModel.rows.indices.contains(index) {
                    proxy.scrollTo(viewModel.rows[index].command)
                }
            }
        }
    }

    /// Quick Open's budget, or the room the card's place leaves.
    private var listMaxHeight: CGFloat {
        min(PopupGeometry.listBudget(scale: scale), room)
    }
}
