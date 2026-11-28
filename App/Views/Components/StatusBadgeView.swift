import SwiftUI

/// The status letter at the start of a change row (Floating Glass spec §9): 11 bold, bare on the glass in its status
/// colour (A `StatusAddedText`, M `StatusModifiedText`, D `StatusDeletedText`, ? `StatusUntrackedText`, …), white on a
/// focused selection; a conflict is a white letter on its `StatusConflictedBadge` plate (radius 4).
struct StatusBadgeView: View {
    let status: GitChangeStatus
    /// The letter's column; `nil`: the plate's size.
    var width: CGFloat?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.backgroundProminence) private var backgroundProminence

    var body: some View {
        Text(verbatim: status.badgeLetter)
            .uiFont(Typography.statusLetter)
            .foregroundStyle(letterColor)
            .frame(width: width ?? scale.length(Layout.statusBadgeSize), height: scale.length(Layout.statusBadgeSize))
            .background {
                if let plate = status.letterPlateAsset {
                    RoundedRectangle(cornerRadius: Layout.Radius.keyCap).fill(palette.asset(plate))
                }
            }
            .accessibilityLabel(Text(verbatim: status.label(locale: locale)))
            .help(Text(verbatim: status.label(locale: locale)))
    }

    /// White on a focused selection or on the conflict plate; the status colour otherwise.
    private var letterColor: Color {
        isOnSelection ? palette.onSelection : palette.statusBadgeText(status)
    }

    private var isOnSelection: Bool {
        backgroundProminence == .increased
    }
}
