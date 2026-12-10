import SwiftUI

/// The commit button (git spec §6): primary, 28 pt, "Commit" or "Amend" with the ⌘↩ cap; "Committing…" with a spinner
/// while git runs, at full strength so the spinner reads. `CommitAreaView` drops the cap in a narrow sidebar.
struct CommitButtonView: View {
    let isAmending: Bool
    let isCommitting: Bool
    let isEnabled: Bool
    var showsKeyCap = true
    let commit: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.keymap) private var keymap

    var body: some View {
        Button(action: commit) {
            HStack(spacing: scale.length(Layout.commitButtonContentGap)) {
                if isCommitting {
                    CommitSpinnerView()
                    Text("git.commit.committing", tableName: "Git")
                        .lineLimit(1)
                } else {
                    Text(isAmending ? "git.commit.amend" : "git.commit.action", tableName: "Git")
                        .lineLimit(1)
                    if showsKeyCap, let shortcut = keymap.shortcut(for: .commit) {
                        CommitKeyCapView(shortcut: shortcut)
                    }
                }
            }
        }
        .buttonStyle(PrimaryButtonStyle(cornerRadius: Layout.commitButtonRadius))
        .disabled(!isEnabled && !isCommitting) // A running commit ignores the click: `canCommit` is false.
        .commitControlProbe(.commitButton)
    }
}
