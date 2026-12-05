import SwiftUI

/// One hunk header's actions at the trailing end of its row (HUNKS, option A): Discard Hunk… and Stage Hunk, or Unstage
/// Hunk, as raised chips like the header's Stage file. Glyphs only when the titles would cover the `@@` text
/// (`DiffHunkHeaderLayout`); the title stays the tooltip and the VoiceOver label. VoiceOver reads the group as
/// "Hunk 2 of 5".
struct HunkHeaderChips: View {
    let actions: [GitHunkAction]
    let index: Int
    let count: Int
    let isCompact: Bool
    let perform: (GitHunkAction) -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.diffHunkChipGap)) {
            ForEach(actions) { action in
                chip(action)
            }
        }
        .padding(.leading, scale.length(Layout.diffHunkChipsLead))
        .padding(.trailing, scale.length(Layout.diffHunkChipsTrailing))
        .frame(maxHeight: .infinity)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: position))
    }

    private func chip(_ action: GitHunkAction) -> some View {
        let title = action.title(locale: locale)
        return Button {
            perform(action)
        } label: {
            HStack(spacing: scale.length(Layout.diffChipGap)) {
                Image(systemName: action.symbol)
                    .uiFont(Typography.diffChipGlyph)
                    .foregroundStyle(tint(action))
                    .accessibilityHidden(true)
                if !isCompact {
                    Text(verbatim: title)
                        .uiFont(Typography.diffControl)
                        .foregroundStyle(palette.label)
                }
            }
            .padding(
                .horizontal,
                scale.length(isCompact ? Layout.diffHunkCompactChipPadding : Layout.diffChipPadding)
            )
            .frame(height: scale.length(Layout.diffHunkChipHeight))
            .background {
                ChipPlate(state: .selected, isSelected: false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(Text(verbatim: title))
        .accessibilityLabel(Text(verbatim: title))
    }

    private func tint(_ action: GitHunkAction) -> Color {
        action == .discard ? palette.asset(.statusDeletedText) : palette.asset(.accentColor)
    }

    private var position: String {
        String(
            localized: "git.hunk.position \(index + 1) \(count)",
            table: "Git", bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
    }
}
