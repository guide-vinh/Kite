import SwiftUI

/// A switch card's trailing buttons (G04): Cancel with its esc key cap, then the card's primary button.
struct BranchCardButtons<Primary: View>: View {
    let cancel: (() -> Void)?
    @ViewBuilder let primary: Primary
    @Environment(\.uiScale) private var scale

    var body: some View {
        HStack(spacing: scale.length(Layout.branchCardSpacing)) {
            Spacer(minLength: 0)
            if let cancel {
                Button(action: cancel) {
                    HStack(spacing: scale.length(Layout.branchCardKeyCapGap)) {
                        Text("git.switch.cancel", tableName: "Git")
                        KeyCapView(text: Shortcut(key: KeyEquivalent.escape.character, modifiers: []).displayText())
                    }
                }
                .buttonStyle(SecondaryChipButtonStyle())
                .commitControlProbe(.cardCancel)
            }
            primary
        }
    }
}

extension BranchCardButtons where Primary == EmptyView {
    init(cancel: (() -> Void)?) {
        self.cancel = cancel
        primary = EmptyView()
    }
}
