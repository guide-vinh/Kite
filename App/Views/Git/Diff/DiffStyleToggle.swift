import EditorKit
import SwiftUI

/// Unified · Split (spec §7): a 22 pt segmented control, `TabStripBackground` track with a `ChipFill` item.
struct DiffStyleToggle: View {
    @Binding var style: DiffViewStyle

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            item(.unified, title: "git.diff.unified")
            item(.split, title: "git.diff.split")
        }
        .padding(scale.length(Layout.diffToggleInset))
        .frame(height: scale.length(Layout.diffControlHeight))
        .background(palette.tabStripBackground, in: RoundedRectangle(cornerRadius: Layout.Radius.chip))
        .fixedSize()
    }

    private func item(_ value: DiffViewStyle, title: LocalizedStringKey) -> some View {
        let isSelected = style == value
        return Button {
            style = value
        } label: {
            Text(title, tableName: "Git")
                .uiFont(Typography.diffControl)
                .foregroundStyle(isSelected ? palette.label : palette.secondaryLabel)
                .padding(.horizontal, scale.length(Layout.diffToggleItemPadding))
                .frame(maxHeight: .infinity)
                .background {
                    if isSelected {
                        ChipPlate(state: .selected, isSelected: false)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
