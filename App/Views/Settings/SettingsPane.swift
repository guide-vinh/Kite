import SwiftUI

/// The frame of one Settings tab: a form at the Settings width, drawn on the window theme's content background with
/// its text colour.
struct SettingsPane<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        Form {
            content
        }
        .formStyle(.columns)
        .foregroundStyle(palette.label)
        .padding(Layout.settingsContentPadding)
        .frame(width: Layout.settingsContentWidth)
        .fixedSize(horizontal: false, vertical: true)
        .background(palette.contentBackground.ignoresSafeArea())
    }
}
