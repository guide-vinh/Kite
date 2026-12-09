import SwiftUI

/// A project whose Supervisor waits on a decision (HUBV2), merged with its Supervisor row so the project is listed
/// once: the avatar, the name, the state chip and the age; the question(s) as written; the task and branch line; then
/// Answer in Coordinator (types a draft at the Coordinator's prompt, never Return), Jump to Session or Start
/// Supervisor, and Open Project.
struct HubDashboardDecisionCard: View {
    let row: HubSupervisorRow
    let dashboard: HubDashboardViewModel
    let now: Date
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous)
        VStack(alignment: .leading, spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            HStack(spacing: scale.length(Layout.hubDashboardItemSpacing)) {
                avatar
                HubDashboardRowHeader(row: row, now: now)
            }
            ForEach(row.decisions, id: \.self) { decision in
                Text(verbatim: decision)
                    .uiFont(Typography.branchRowDetail)
                    .foregroundStyle(palette.label)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            HubDashboardRowLines(row: row, showsDoing: false)
            HubDashboardActionsLine(
                row: row, actions: HubDashboardAction.actions(for: row, onCard: true), dashboard: dashboard
            )
        }
        .padding(scale.length(Layout.hubDashboardCardPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.sunFill.opacity(Layout.hubDashboardDecisionFillOpacity), in: shape)
        .overlay {
            shape.strokeBorder(palette.sunFill, lineWidth: Layout.hubDashboardDecisionStroke)
        }
        .accessibilityElement(children: .contain)
    }

    private var avatar: some View {
        let size = scale.length(Layout.hubDashboardAvatarSize)
        let folder = row.folder ?? URL(filePath: row.name)
        return ProjectRailAvatarView(
            initials: ProjectInitials.make(from: folder.lastPathComponent), avatar: ProjectAvatarColor(path: folder),
            size: size, projectURL: row.folder, cornerRadius: size * Layout.hubDashboardAvatarCornerShare,
            initialsFont: FontToken(size: size * Layout.hubDashboardAvatarInitialsShare, weight: .semibold)
        )
        .accessibilityHidden(true)
    }
}
