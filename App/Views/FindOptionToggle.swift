import SwiftUI

/// One Find in Files option (Match Case, Match Whole Word, Use Regular Expression): a glyph button (an SF Symbol, or
/// ".*" for regex: `FindOptionGlyph`, UX2-32) that shows its state with the `AccentSoft` plate and an `AccentText`
/// glyph when on (Floating Glass spec §9 "Icon button on"). The title is the VoiceOver label and, without `help`, the
/// tooltip; VoiceOver reads it as a toggle.
struct FindOptionToggle: View {
    @Binding var isOn: Bool
    let glyph: FindOptionGlyph
    let title: String
    /// A longer tooltip (the title plus a note); `nil` uses the title.
    var help: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let state = PopupScopeChipStyle.state(isSelected: isOn)
        return Button {
            isOn.toggle()
        } label: {
            glyphView
                .foregroundStyle(palette.asset(state.glyph))
                .frame(
                    width: scale.length(Layout.findOptionToggleSize),
                    height: scale.length(Layout.findOptionToggleSize)
                )
                .background {
                    if let fill = state.fill(on: .panel) {
                        RoundedRectangle(cornerRadius: Layout.statusBadgeCornerRadius).fill(palette.asset(fill))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help ?? title)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(Text(isOn ? "find.option.on" : "find.option.off", tableName: "Search"))
    }

    @ViewBuilder private var glyphView: some View {
        switch glyph {
        case let .symbol(name):
            Image(systemName: name)
                .uiFont(Typography.callout)
        case let .text(text):
            Text(verbatim: text)
                .uiFont(Typography.callout)
                .monospaced()
                .fontWeight(.semibold)
        }
    }
}
