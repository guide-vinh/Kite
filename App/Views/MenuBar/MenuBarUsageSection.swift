import SwiftUI

/// The account usage at the top of the menu bar panel: per tool a header ("Claude usage", with "Updated at" for an old
/// value) over its limit windows; without any report, one line that says when it will show.
struct MenuBarUsageSection: View {
    let accounts: [MenuBarUsageAccount]
    let now: Date
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    private var text: MenuBarUsageText {
        MenuBarUsageText(bundle: LocalizedBundle.bundle(for: locale), locale: locale, timeZone: timeZone)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if accounts.isEmpty {
                header(text.noDataTitle, updated: nil)
                Text(verbatim: text.noData)
                    .uiFont(Typography.menuBarNote)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, scale.length(Layout.menuBarSectionInset))
            }
            ForEach(accounts, id: \.tool) { account in
                header(text.header(account.tool), updated: account.updatedAt)
                    .accessibilityHidden(true) // Each window's label says both.
                ForEach(account.windows, id: \.kind) { window in
                    MenuBarUsageRow(window: window, isStale: account.isStale, text: text)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: text.label(window, of: account, now: now)))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .padding(.vertical, scale.length(Layout.menuBarSectionInset))
    }

    private func header(_ title: String, updated: Date?) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: title)
                .uiFont(Typography.sectionHeader)
            Spacer()
            if let updated {
                Text(verbatim: text.updated(updated, now: now))
                    .uiFont(Typography.menuBarRowDetail)
                    .monospacedDigit()
            }
        }
        .foregroundStyle(palette.secondaryLabel)
        .lineLimit(1)
        .frame(height: scale.length(Layout.menuBarGroupHeaderHeight))
    }
}
