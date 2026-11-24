import SwiftUI

/// A board row's third line (G3): the project's name (11, `SecondaryLabel`) and, after " · ", its branch
/// (`AccentText`), as wide as the line leaves it and cut only when it does not fit (`MenuBarBranchLineLayout`); a
/// project that is not a repository shows its
/// name alone. VoiceOver reads the row's own label, not this.
struct SessionsBoardPlaceLine: View {
    let projectName: String
    let branch: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        MenuBarBranchLineLayout(
            gap: 0, minWidth: scale.length(Layout.menuBarBranchMinWidth),
            maxWidth: .infinity
        ) {
            Text(verbatim: projectName)
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
            if let branch {
                MenuBarBranchText(
                    branch: branch,
                    separator: MenuBarRowText.headerSeparator(
                        bundle: LocalizedBundle.bundle(for: locale),
                        locale: locale
                    ),
                    font: Typography.menuBarRowDetail, color: palette.accentText
                )
            }
        }
        .accessibilityHidden(true)
    }
}
