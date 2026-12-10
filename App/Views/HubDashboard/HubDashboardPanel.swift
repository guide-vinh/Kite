import SwiftUI

/// The Coordinator dashboard's panel (HUBV2, option A): the title and the summary line with Hide, the decisions
/// waiting (cards), every other Supervisor (rows), lines of the files that were not understood, and the footer naming
/// where the facts come from and how fresh they are, with Refresh. Facts only from the hub's files and the sessions
/// board; nothing of a transcript or a terminal.
struct HubDashboardPanel: View {
    let dashboard: HubDashboardViewModel
    let hide: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let snapshot = dashboard.snapshot
        let now = dashboard.now
        VStack(alignment: .leading, spacing: 0) {
            HubDashboardHeader(snapshot: snapshot, hide: hide)
            divider
            ScrollView {
                VStack(alignment: .leading, spacing: scale.length(Layout.hubDashboardSectionSpacing)) {
                    if let snapshot {
                        HubDashboardSections(snapshot: snapshot, dashboard: dashboard, now: now)
                    }
                }
                .padding(scale.length(Layout.hubDashboardPadding))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            divider
            footer(now: now)
        }
        .background { FloatingCardBackground() }
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous))
        .onAppear { dashboard.panelAppeared() }
        .onDisappear { dashboard.panelDisappeared() }
    }

    private var divider: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.hairlineWidth)
    }

    private func footer(now: Date) -> some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        let text = dashboard.watchFailed
            ? HubDashboardText.notWatching(bundle: bundle, locale: locale)
            : HubDashboardText.footer(
                readAt: dashboard.sources?.readAt, now: now, isReading: dashboard.isReading, bundle: bundle,
                locale: locale
            )
        return HStack(spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            Text(verbatim: text)
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            Button {
                dashboard.refresh()
            } label: {
                Label {
                    Text(verbatim: HubDashboardText.refresh(bundle: bundle, locale: locale))
                } icon: {
                    Image(systemName: SymbolName.hubDashboardRefresh)
                }
                .uiFont(Typography.menuBarRowDetail)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(palette.secondaryLabel)
        }
        .padding(.horizontal, scale.length(Layout.hubDashboardPadding))
        .frame(height: scale.length(Layout.hubDashboardFooterHeight))
    }
}
