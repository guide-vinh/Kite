import SwiftUI

/// One group of the Settings body (Floating Glass spec §2): an 11 pt semibold `SecondaryLabel` title over a
/// `CardBackground` box (radius `Layout.Radius.group`, 1 pt `Separator` edge) holding the rows, which put
/// `SettingsRowDivider` hairlines between themselves; an optional footnote under the box.
struct SettingsGroup<Content: View>: View {
    let title: Text
    var footnote: Text?
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.settingsGroupTitleGap) {
            title
                .font(Typography.settingsGroupTitle)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.horizontal, Layout.settingsGroupTitleInset)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                content
            }
            .background(palette.cardBackground, in: box)
            .overlay { box.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth) }
            if let footnote {
                footnote
                    .font(Typography.settingsHint)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Layout.settingsGroupTitleInset)
                    .padding(.top, Layout.settingsGroupFooterGap - Layout.settingsGroupTitleGap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var box: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }
}

/// The hairline between two rows of a `SettingsGroup`, inset like the rows' text.
struct SettingsRowDivider: View {
    @Environment(\.palette) private var palette

    var body: some View {
        palette.separator
            .frame(height: Layout.hairlineWidth)
            .padding(.leading, Layout.settingsRowHorizontalPadding)
            .accessibilityHidden(true)
    }
}
