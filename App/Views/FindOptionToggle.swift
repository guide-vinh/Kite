import SwiftUI

/// One Find in Files option (Match Case, Match Whole Word, Use Regular Expression): an SF Symbol button that shows its
/// state with the accent fill (white glyph) when on. The title is the VoiceOver label and, without `help`, the tooltip;
/// VoiceOver reads it as a toggle.
struct FindOptionToggle: View {
    @Binding var isOn: Bool
    let symbol: String
    let title: String
    /// A longer tooltip (the title plus a note); `nil` uses the title.
    var help: String?
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Image(systemName: symbol)
                .font(Typography.callout)
                .foregroundStyle(isOn ? palette.onSelection : palette.secondaryLabel)
                .frame(width: Layout.findOptionToggleSize, height: Layout.findOptionToggleSize)
                .background {
                    RoundedRectangle(cornerRadius: Layout.statusBadgeCornerRadius)
                        .fill(isOn ? palette.selectionFill : palette.clear)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help ?? title)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(Text(isOn ? "find.option.on" : "find.option.off", tableName: "Search"))
    }
}
