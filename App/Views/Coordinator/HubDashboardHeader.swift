import SwiftUI

/// The panel's header (HUBV2): "Dashboard", the summary line ("1 working · 2 need you"), and Hide.
struct HubDashboardHeader: View {
    let snapshot: HubDashboardSnapshot?
    let hide: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        HStack(alignment: .top, spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.hubDashboardLineSpacing)) {
                Text(verbatim: HubDashboardText.title(bundle: bundle, locale: locale))
                    .uiFont(Typography.sessionsBoardTitle)
                    .foregroundStyle(palette.label)
                    .accessibilityAddTraits(.isHeader)
                if let summary = snapshot.map({ HubDashboardText.summary($0, bundle: bundle, locale: locale) }),
                   !summary.isEmpty
                {
                    Text(verbatim: summary)
                        .uiFont(Typography.menuBarRowDetail)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button(action: hide) {
                Text(verbatim: HubDashboardText.hide(bundle: bundle, locale: locale))
            }
            .buttonStyle(SessionsBoardReviewButtonStyle())
        }
        .padding(.horizontal, scale.length(Layout.hubDashboardPadding))
        .padding(.vertical, scale.length(Layout.hubDashboardHeaderPadding))
    }
}
