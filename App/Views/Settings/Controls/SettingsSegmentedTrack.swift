import SwiftUI

/// The drawn track and items of `SettingsSegmentedControl`, inside its focusable wrapper, which owns the focus.
///
/// Assistive apps see the items through `SettingsSegmentedAccessibility`, laid over the track: radio buttons whose
/// frames are the drawn items' bounds (SEGAX: a stand-in with its own layout put "Bar" over the drawn "Underline").
struct SettingsSegmentedTrack<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String
    let isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var track: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element) { index, option in
                item(option)
                    .anchorPreference(key: SettingsSegmentFramesKey.self, value: .bounds) { [index: $0] }
            }
        }
        .padding(scale.length(Layout.segmentedTrackInset))
        .frame(height: scale.length(Layout.segmentedTrackHeight))
        .background(palette.asset(SettingsControlStyle.segmentedTrack), in: track)
        .overlay {
            track.strokeBorder(palette.asset(SettingsControlStyle.segmentedTrackEdge), lineWidth: Layout.hairlineWidth)
        }
        .accessibilityHidden(true)
        .overlayPreferenceValue(SettingsSegmentFramesKey.self) { anchors in
            GeometryReader { proxy in
                SettingsSegmentedAccessibility(
                    segments: segments(anchors, in: proxy),
                    chosen: options.firstIndex(of: selection),
                    select: { selection = options[$0] }
                )
            }
            .allowsHitTesting(false)
        }
        .modifier(SettingsFocusRing(shape: track, isFocused: isFocused))
    }

    /// Each option's title and drawn frame in the track (`.zero` before its item is laid out).
    private func segments(
        _ anchors: [Int: Anchor<CGRect>], in proxy: GeometryProxy
    ) -> [SettingsSegmentedAccessibility.Segment] {
        options.enumerated().map { index, option in
            let frame = anchors[index].map { proxy[$0] } ?? .zero
            return SettingsSegmentedAccessibility.Segment(title: title(option), frame: frame)
        }
    }

    private func item(_ option: Value) -> some View {
        let isSelected = option == selection
        let chip = RoundedRectangle(cornerRadius: Layout.Radius.segment, style: .continuous)
        return Text(verbatim: title(option))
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
