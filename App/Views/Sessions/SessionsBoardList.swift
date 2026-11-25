import SwiftUI

/// The sessions board card's rows (G3): every agent tab of every open project in the shared snapshot's order
/// (`SessionsBoardViewModel.rows`: the ones that need the user first), each a `SessionsBoardRowView`, the keyboard's
/// row selected; or the empty state.
///
/// The list is as tall as its rows, up to `Layout.sessionsBoardListMaxHeight` or the room the window leaves under the
/// card's top for `fixedHeight` (`PopupGeometry.room`), past which it scrolls. A
/// scrolling list shows that it scrolls (`MenuBarScrollCue`): its bottom edge fades while rows lie below, its top edge
/// once it is scrolled down (an alpha mask, so the fades never take a click). A new selection scrolls into view.
/// While on screen it tells the board it is visible (`boardAppeared()` / `boardDisappeared()`), so the clock ticks and
/// the agent tabs' facts are read.
struct SessionsBoardList: View {
    let board: SessionsBoardViewModel
    let card: SessionsBoardCardViewModel
    /// The card's parts around the list (`PopupGeometry.room`).
    let fixedHeight: CGFloat
    @State private var offset: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @Environment(\.popupContentHeight) private var windowHeight
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    /// Send to Coordinator… in each row's context menu (G9); `nil` leaves it out.
    @Environment(\.hubHandoff) private var hubHandoff

    private nonisolated static let space = "sessionsBoard.list"

    var body: some View {
        let rows = board.rows
        Group {
            if rows.isEmpty {
                empty
            } else {
                list(rows, selected: card.selectedRow(in: rows)?.id)
            }
        }
        .onAppear(perform: board.boardAppeared)
        .onDisappear(perform: board.boardDisappeared)
    }

    /// The row's Send to Coordinator…: the card closes first, then the row's window comes forward with its sheet.
    private func sendToCoordinator(_ row: MenuBarSessionRow) -> HubHandoffMenuEntry? {
        hubHandoff.map { handoff in
            card.sendToCoordinator(handoff.menuEntry(
                for: row.target, reveal: true, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
        }
    }

    private func list(_ rows: [MenuBarSessionRow], selected: UUID?) -> some View {
        let room = PopupGeometry.room(
            contentHeight: windowHeight,
            top: Layout.quickOpenTopInset,
            fixedHeight: fixedHeight + 2 * scale.length(Layout.sessionsBoardListInset) // The insets around the list.
        )
        let viewport = min(contentHeight, scale.length(Layout.sessionsBoardListMaxHeight), room)
        let cue = MenuBarScrollCue(offset: offset, contentHeight: contentHeight, viewportHeight: viewport)
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        SessionsBoardRowView(
                            row: row, now: board.now, isSelected: row.id == selected, canReview: board.canReview(row),
                            sendToCoordinator: sendToCoordinator(row),
                            onOpen: { card.open(row, board: board) }, onReview: { card.review(row, board: board) }
                        )
                        .id(row.id)
                    }
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
                    offset = -frame.minY
                    contentHeight = frame.height
                }
            }
            .coordinateSpace(name: Self.space)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: viewport)
            .mask { fadeMask(cue) }
            // Outside the scroll view: the content ends at the last row, so a list scrolled to it fades no more.
            .padding(.vertical, scale.length(Layout.sessionsBoardListInset))
            .onChange(of: selected, initial: true) { _, id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    /// Opaque, fading out at the edges `cue` names.
    private func fadeMask(_ cue: MenuBarScrollCue) -> some View {
        VStack(spacing: 0) {
            if cue.fadesTop {
                fade(from: .bottom, to: .top)
            }
            Rectangle()
            if cue.fadesBottom {
                fade(from: .top, to: .bottom)
            }
        }
    }

    private func fade(from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(colors: [palette.label, palette.clear], startPoint: start, endPoint: end)
            .frame(height: scale.length(Layout.menuBarScrollFadeHeight))
    }

    private var empty: some View {
        Text(verbatim: SessionsBoardText.empty(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.sessionsBoardEmpty)
            .foregroundStyle(palette.secondaryLabel)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(maxWidth: .infinity, minHeight: scale.length(Layout.sessionsBoardEmptyHeight))
    }
}
