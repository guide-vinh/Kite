import SwiftUI

/// A Changes section header (git spec §4): 24 pt, the title in 11 semibold `SecondaryLabel` and its count, then the
/// trailing "Stage all" / "Unstage all" link in `AccentText`, hidden when the section is empty. Conflicted has no link:
/// conflicts are resolved one by one.
struct GitSectionHeaderView: View {
    let section: GitChangeSection
    let performLink: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            Text(verbatim: section.title)
                .uiFont(Typography.changeSectionTitle)
                .lineLimit(1)
            Text(section.rows.count, format: .number)
                .uiFont(Typography.sectionCount)
                .monospacedDigit()
            Spacer(minLength: 0)
            if !section.rows.isEmpty, let link {
                Button(action: performLink) {
                    Text(link, tableName: "Git")
                        .uiFont(Typography.changeSectionLink)
                        .foregroundStyle(palette.accentText)
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(palette.secondaryLabel)
        .padding(.leading, scale.length(Layout.changeHeaderLeadingPadding))
        .padding(.trailing, scale.length(Layout.changeHeaderTrailingPadding))
        .frame(minHeight: scale.length(Layout.changeSectionHeaderHeight))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }

    private var link: LocalizedStringKey? {
        switch section.kind {
        case .staged: "git.changes.unstageAll"
        case .unstaged, .untracked: "git.changes.stageAll"
        case .conflicted: nil
        }
    }
}
