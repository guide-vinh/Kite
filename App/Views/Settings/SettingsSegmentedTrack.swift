import SwiftUI

/// The drawn track and items of `SettingsSegmentedControl`, inside its focusable wrapper, which owns the focus.
struct SettingsSegmentedTrack<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> Text
    let isFocused: Bool
    @Environment(\.uiScale) private var scale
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
        .padding(scale.length(Layout.segmentedTrackInset))
        .frame(height: scale.length(Layout.segmentedTrackHeight))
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
            .uiFont(Typography.segmentedItem(selected: isSelected))
            .foregroundStyle(palette.asset(SettingsControlStyle.segmentedItem(isSelected: isSelected)))
            .lineLimit(1)
            .padding(.horizontal, scale.length(Layout.segmentedItemPadding))
            .frame(maxHeight: .infinity)
            .background {
                if isSelected, let fill = SettingsControlStyle.segmentedChip.fill(on: .band, theme: palette.theme) {
                    chip
                        .fill(palette.asset(fill))
                        .overlay { chipEdge(chip) }
                        .shadow(
                            color: SettingsControlStyle.segmentedChip.castsShadow ? palette.chipShadow : palette.clear,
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
        if let edge = SettingsControlStyle.segmentedChip.edge(theme: palette.theme) {
            chip.strokeBorder(palette.asset(edge), lineWidth: Layout.chipEdgeWidth)
        }
    }
}
