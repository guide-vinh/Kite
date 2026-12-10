import SwiftUI

/// The body of one Settings tab (Floating Glass spec §2): one floating panel (`FloatingCardBackground`, radius 10,
/// padding 18 / 20) whose groups (`SettingsGroup`) scroll when they do not fit the fixed window.
struct SettingsPane<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: scale.length(Layout.settingsSectionSpacing)) {
                content
            }
            .padding(.horizontal, scale.length(Layout.settingsBodyHorizontalPadding))
            .padding(.vertical, scale.length(Layout.settingsBodyVerticalPadding))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.automatic)
        .foregroundStyle(palette.label)
        .background { FloatingCardBackground() }
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous))
    }
}
