import SwiftUI

/// The drawn track and items of `SettingsSegmentedControl`, inside its focusable wrapper, which owns the focus.
struct SettingsSegmentedTrack<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> Text
    let isFocused: Bool
    @Environment(\.palette) private var palette

    private var track: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }

    var body: some View {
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
        .modifier(SettingsFocusRing(shape: track, isFocused: isFocused))
    }

    private func item(_ option: Value) -> some View {
        let isSelected = option == selection
        let chip = RoundedRectangle(cornerRadius: Layout.Radius.segment, style: .continuous)
        return title(option)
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
            .onTapGesture {
                selection = option
            }
    }

    @ViewBuilder private func chipEdge(_ chip: RoundedRectangle) -> some View {
        if let edge = ChipState.selected.edge(theme: palette.theme) {
            chip.strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }
}
