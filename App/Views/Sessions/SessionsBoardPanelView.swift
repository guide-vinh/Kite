import SwiftUI

/// The sessions board as a sidebar tool window (G3, form A prototype): the Sessions segment shows the board's rows
/// (`SessionsBoardList`) under the navigator, beside the terminal the user types in. Without a board in the
/// environment (a workspace rendered on its own) it shows nothing.
struct SessionsBoardPanelView: View {
    @Environment(\.sessionsBoard) private var board

    var body: some View {
        Group {
            if let board {
                SessionsBoardList(board: board)
            } else {
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
