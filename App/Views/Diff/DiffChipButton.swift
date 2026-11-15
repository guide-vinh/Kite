import SwiftUI

/// Stage file / Unstage file / Mark resolved at the header's trailing end (spec §7): a 22 pt raised chip.
struct DiffChipButton: View {
    let action: DiffChipAction
    /// `false` in a narrow header: the glyph alone, the title still read by VoiceOver and the tooltip.
    let showsTitle: Bool
    /// Why the chip is disabled (Mark resolved while conflicts remain, UX2-42); `nil` when it can run. Shown as the
    /// tooltip in place of the title.
    var blockedReason: String?
    let perform: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: perform) {
            HStack(spacing: scale.length(Layout.diffChipGap)) {
                Image(systemName: glyph)
                    .uiFont(Typography.diffChipGlyph)
                    .foregroundStyle(isBlocked ? palette.disabledLabel : palette.asset(.accentColor))
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(title, tableName: "Git")
                        .uiFont(Typography.diffControl)
                        .foregroundStyle(isBlocked ? palette.disabledLabel : palette.label)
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
        .disabled(isBlocked)
        .help(blockedReason.map { Text(verbatim: $0) } ?? Text(title, tableName: "Git"))
        .accessibilityLabel(Text(title, tableName: "Git"))
        .accessibilityHint(blockedReason.map { Text(verbatim: $0) } ?? Text(verbatim: ""))
    }

    private var isBlocked: Bool {
        blockedReason != nil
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
