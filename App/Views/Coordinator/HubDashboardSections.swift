import SwiftUI

/// The panel's scrolling content (HUBV2): "Waiting for you" with the decision cards, "Supervisors" with the other
/// rows, a file that was not read, the empty state, and the lines that were not understood.
struct HubDashboardSections: View {
    let snapshot: HubDashboardSnapshot
    let dashboard: HubDashboardViewModel
    let now: Date
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        if let problem = snapshot.projectsProblem {
            problemLine(HubDashboardText.problem(
                problem,
                file: FileManagerHubDashboardReader.projectsFileName,
                bundle: bundle,
                locale: locale
            ))
        } else if snapshot.rows.isEmpty {
            Text(verbatim: HubDashboardText.empty(bundle: bundle, locale: locale))
                .uiFont(Typography.branchRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let problem = snapshot.ledgerProblem {
            problemLine(HubDashboardText.problem(
                problem,
                file: FileManagerHubDashboardReader.ledgerFileName,
                bundle: bundle,
                locale: locale
            ))
        }
        let decisions = snapshot.decisionRows
        if !decisions.isEmpty {
            HubDashboardSectionTitle(
                title: HubDashboardText.decisionsSection(bundle: bundle, locale: locale),
                count: decisions.count
            )
            VStack(spacing: scale.length(Layout.hubDashboardCardSpacing)) {
                ForEach(decisions) { HubDashboardDecisionCard(row: $0, dashboard: dashboard, now: now) }
            }
        }
        let supervisors = snapshot.supervisorRows
        if !supervisors.isEmpty {
            HubDashboardSectionTitle(
                title: HubDashboardText.supervisorsSection(bundle: bundle, locale: locale),
                count: supervisors.count
            )
            VStack(spacing: 0) {
                ForEach(supervisors) { HubDashboardRowView(row: $0, dashboard: dashboard, now: now) }
            }
            .padding(.horizontal, -scale.length(Layout.hubDashboardRowPadding))
        }
        if !snapshot.otherLines.isEmpty {
            HubDashboardSectionTitle(
                title: HubDashboardText.otherSection(bundle: bundle, locale: locale),
                count: snapshot.otherLines.count
            )
            ForEach(Array(snapshot.otherLines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
                    .uiFont(Typography.menuBarRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
        }
    }

    private func problemLine(_ text: String) -> some View {
        Label {
            Text(verbatim: text)
        } icon: {
            Image(systemName: SymbolName.hubDashboardProblem)
        }
        .uiFont(Typography.branchRowDetail)
        .foregroundStyle(palette.secondaryLabel)
    }
}
