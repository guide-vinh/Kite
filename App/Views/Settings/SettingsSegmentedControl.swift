import SwiftUI

/// The Floating Glass segmented control (spec §9): a `HoverFill` track with a `Separator` edge (radius
/// `Layout.Radius.group`) and one item per option (11.5, `SecondaryLabel`); the selected item is a raised chip
/// (`ChipFill`, `ChipHighlight`, chip shadow; radius `Layout.Radius.segment`) with 600 `Label` text. Each item is a
/// button with the selected trait; the group reads as `label`.
struct SettingsSegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> Text
    let label: Text
    @Environment(\.palette) private var palette

    var body: some View {
        let track = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                item(option)
            }
        }
        .padding(Layout.segmentedTrackInset)
        .frame(height: Layout.segmentedTrackHeight)
        .background(palette.asset(SettingsControlStyle.segmentedTrack), in: track)
        .overlay {
            track.strokeBorder(palette.asset(SettingsControlStyle.segmentedTrackEdge), lineWidth: Layout.hairlineWidth)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func item(_ option: Value) -> some View {
        let isSelected = option == selection
        let chip = RoundedRectangle(cornerRadius: Layout.Radius.segment, style: .continuous)
        return Button {
            selection = option
        } label: {
            title(option)
                .font(Typography.segmentedItem(selected: isSelected))
                .foregroundStyle(palette.asset(SettingsControlStyle.segmentedItem(isSelected: isSelected)))
                .lineLimit(1)
                .padding(.horizontal, Layout.segmentedItemPadding)
                .frame(maxHeight: .infinity)
                .background {
                    if isSelected {
                        chip
                            .fill(palette.chipFill)
                            .overlay { chipEdge(chip) }
                            .shadow(
                                color: palette.chipShadow,
                                radius: Elevation.chip.layerRadius,
                                y: Elevation.chip.offsetY
                            )
                    }
                }
                .contentShape(chip)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private func chipEdge(_ chip: RoundedRectangle) -> some View {
        if let edge = ChipState.selected.edge(theme: palette.theme) {
            chip.strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }
}
