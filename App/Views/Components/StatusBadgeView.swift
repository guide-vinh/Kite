import SwiftUI

/// The 16×16 status letter at the end of a change row, tinted by status. On a selected (accent-filled) row it
/// switches to a translucent white fill with a white letter.
struct StatusBadgeView: View {
    let status: GitChangeStatus
    @Environment(\.palette) private var palette

    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        Text(verbatim: status.badgeLetter)
            .font(Typography.badgeLetter)
            .foregroundStyle(isOnSelection ? palette.onSelection : palette.statusBadgeText(status))
            .frame(width: Layout.statusBadgeSize, height: Layout.statusBadgeSize)
            .background(
                isOnSelection ? palette.statusBadgeOnSelection : palette.statusBadgeBackground(status),
                in: RoundedRectangle(cornerRadius: Layout.statusBadgeCornerRadius)
            )
            .accessibilityLabel(Text(verbatim: status.label))
            .help(Text(verbatim: status.label))
    }

    private var isOnSelection: Bool {
        backgroundProminence == .increased
    }
}
