import SwiftUI

/// A Changes section header (git spec §4): 24 pt, the title in 11 semibold `SecondaryLabel` and its count, then the
/// trailing "Stage all" / "Unstage all" link in `AccentText`, hidden when the section is empty. Conflicted has no link:
/// conflicts are resolved one by one. In a narrow sidebar the link shrinks to its glyph; the title and count never do.
struct GitSectionHeaderView: View {
    let section: GitChangeSection
    let performLink: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.changesSectionHeaderProbe) private var probe
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            heading
            if !section.rows.isEmpty, let link {
                ViewThatFits(in: .horizontal) {
                    linkButton(link) {
                        Text(link, tableName: "Git")
                            .uiFont(Typography.changeSectionLink)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    linkButton(link) {
                        Image(systemName: linkGlyph)
                            .uiFont(Typography.changeSectionLink)
                            .onAppear { [probe, kind = section.kind] in
                                probe?.showedGlyph(of: kind)
                            }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(palette.secondaryLabel)
        .padding(.leading, scale.length(Layout.sectionHeaderRowLeadingPadding))
        .padding(.trailing, scale.length(Layout.sectionHeaderRowTrailingPadding))
        .frame(minHeight: scale.length(Layout.changeSectionHeaderHeight))
        .accessibilityElement(children: .contain)
    }

    /// The title and its count: one heading element with no action, named by the title with the count as its value
    /// (AUDIT3 RN6 follow-up); the link beside it is a separate button with its own label.
    private var heading: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            Text(verbatim: section.kind.title(locale: locale))
                .uiFont(Typography.changeSectionTitle)
                .lineLimit(1)
                .fixedSize() // The name and the count stay whole: the link gives way first.
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { [probe, kind = section.kind] width in
                    probe?.measured(title: width, of: kind)
                }
            Text(section.rows.count, format: .number)
                .uiFont(Typography.sectionCount)
                .monospacedDigit()
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: section.kind.title(locale: locale)))
        .accessibilityValue(Text(section.rows.count, format: .number))
        .accessibilityAddTraits(.isHeader)
    }

    /// The link: its words, or only its glyph when they do not fit. The label and tooltip keep the words.
    private func linkButton(_ link: LocalizedStringKey, @ViewBuilder label: () -> some View) -> some View {
        Button(action: performLink, label: label)
            .buttonStyle(.plain)
            .foregroundStyle(palette.accentText)
            .help(Text(link, tableName: "Git"))
            .accessibilityLabel(Text(link, tableName: "Git"))
    }

    private var linkGlyph: String {
        section.kind == .staged ? SymbolName.changeUnstage : SymbolName.changeStage
    }

    private var link: LocalizedStringKey? {
        switch section.kind {
        case .staged: "git.changes.unstageAll"
        case .unstaged, .untracked: "git.changes.stageAll"
        case .conflicted: nil
        }
    }
}
