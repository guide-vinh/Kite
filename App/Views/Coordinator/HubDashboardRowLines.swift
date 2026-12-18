import SwiftUI

/// The lines under a Supervisor's name (HUBV2), shared by the row and the decision card: what it is doing (or why
/// STATUS.md was not read), the ledger task and the branch, and "You're working here directly".
struct HubDashboardRowLines: View {
    let row: HubSupervisorRow
    /// The decision card shows its question instead of `doing`.
    var showsDoing = true
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        if showsDoing, let doing = row.doing {
            Text(verbatim: doing)
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
        }
        if let problem = row.problem {
            Label {
                Text(verbatim: HubDashboardText.problem(problem, bundle: bundle, locale: locale))
            } icon: {
                Image(systemName: SymbolName.hubDashboardProblem)
            }
            .uiFont(Typography.menuBarRowDetail)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
        }
        if let task = taskLine {
            task
                .uiFont(Typography.menuBarRowDetail)
                .lineLimit(1)
        }
        if row.isDirect {
            Label {
                Text(verbatim: HubDashboardText.directNote(bundle: bundle, locale: locale))
            } icon: {
                Image(systemName: SymbolName.hubDashboardDirect)
            }
            .uiFont(Typography.menuBarRowDetail)
            .foregroundStyle(palette.sunText)
            .lineLimit(1)
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// "T-21 · Release 2.4 · release/2.4", the branch in the accent text colour; `nil` when none is known.
    private var taskLine: Text? {
        let task = [row.taskID, row.taskTitle].compactMap(\.self).joined(separator: Self.separator)
        var line = AttributedString(task)
        line.foregroundColor = palette.secondaryLabel
        if let branch = row.branch {
            var part = AttributedString(task.isEmpty ? branch : Self.separator + branch)
            part.foregroundColor = palette.accentText
            line += part
        }
        return line.characters.isEmpty ? nil : Text(line)
    }

    private static let separator = " · "
}
