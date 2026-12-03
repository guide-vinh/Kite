import SwiftUI

/// A Supervisor's first line (HUBV2): the project's name, its state chip and the age of its last report.
struct HubDashboardRowHeader: View {
    let row: HubSupervisorRow
    let now: Date
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            Text(verbatim: row.name)
                .uiFont(Typography.branchRowName)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
            HubDashboardChip(state: row.state)
            Spacer(minLength: 0)
            if let age = HubDashboardText.age(
                since: row.updated, now: now, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ) {
                Text(verbatim: age)
                    .uiFont(Typography.menuBarRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize()
            }
        }
    }
}
