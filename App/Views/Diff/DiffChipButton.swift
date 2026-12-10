import SwiftUI

/// Stage file / Unstage file / Mark resolved at the header's trailing end (spec §7): a 22 pt raised chip.
struct DiffChipButton: View {
    let action: DiffChipAction
    /// `false` in a narrow header: the glyph alone, the title still read by VoiceOver and the tooltip.
    let showsTitle: Bool
    /// What to know before clicking (Mark resolved while conflicts remain: the count, UX2-42); shown as the tooltip in
    /// place of the title and read as the VoiceOver hint. The chip stays enabled: the click asks first (review B-m7).
    var detail: String?
    let perform: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: perform) {
            HStack(spacing: scale.length(Layout.diffChipGap)) {
                Image(systemName: glyph)
                    .uiFont(Typography.diffChipGlyph)
                    .foregroundStyle(palette.asset(.accentColor))
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(title, tableName: "Git")
                        .uiFont(Typography.diffControl)
                        .foregroundStyle(palette.label)
                }
            }
            .padding(.horizontal, scale.length(Layout.diffChipPadding))
            .frame(height: scale.length(Layout.diffControlHeight))
            .background {
                ChipPlate(state: .selected, isSelected: false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(detail.map { Text(verbatim: $0) } ?? Text(title, tableName: "Git"))
        .accessibilityLabel(Text(title, tableName: "Git"))
        .accessibilityHint(detail.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
    }

    private var title: LocalizedStringKey {
        switch action {
        case .stage: "git.diff.stageFile"
        case .unstage: "git.diff.unstageFile"
        case .markResolved: "git.changes.markResolved"
        }
    }

    private var glyph: String {
        switch action {
        case .stage: SymbolName.changeStage
        case .unstage: SymbolName.changeUnstage
        case .markResolved: SymbolName.changeMarkResolved
        }
    }
}
