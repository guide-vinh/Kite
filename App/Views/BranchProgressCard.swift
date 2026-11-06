import SwiftUI

/// The progress content (git spec §3): the spinner plate, "Switching to main…", what is carried, the 4 pt indeterminate
/// bar and Cancel. `cancel` is `nil` during a stash, which runs to its end.
struct BranchProgressCard: View {
    let target: BranchSwitchTarget
    let changes: Int
    let cancel: (() -> Void)?
    @Environment(\.palette) private var palette

    var body: some View {
        BranchCardHeader(
            symbol: SymbolName.branchProgress,
            tint: palette.asset(.accentColor),
            title: BranchPopupText.progressTitle(target.name)
        )
        Text(verbatim: BranchPopupText.progressMessage(changes))
            .uiFont(Typography.branchCardBody)
            .foregroundStyle(palette.secondaryLabel)
        BranchProgressBar()
        BranchCardButtons(cancel: cancel)
    }
}
