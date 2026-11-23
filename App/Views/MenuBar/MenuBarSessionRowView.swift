import SwiftUI

/// One AI session of the menu bar's panel (steps 51, 52). The mark (`MenuBarSessionMark`), then two lines:
/// - the name (13 medium, `Label`), the state chip (`MenuBarStateChip`) and, at the end, the time of the last activity;
/// - the context bar and "62% · 124k/200k" when known, the model's short name (else the agent's) and the activity
///   ("Waiting: permission", "Running Bash"), 11, `SecondaryLabel`; at the end, the project's branch (`AccentText`,
///   under the time, `branchText`).
/// The whole row is one button (`MenuBarItemButtonStyle`: hover plate, also for the keyboard's focus; no tooltip);
/// VoiceOver reads `MenuBarRowAccessibility`.
struct MenuBarSessionRowView: View {
    let row: MenuBarSessionRow
    let now: ContinuousClock.Instant
    /// The row has the keyboard's focus (↑↓ in the list): it shows the hover plate.
    var isFocused = false
    let onOpen: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Button(action: onOpen) {
            HStack(spacing: scale.length(Layout.menuBarMarkGap)) {
                MenuBarSessionMark(state: row.state)
                VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                    nameLine(bundle: bundle)
                    contextLine(bundle: bundle)
                }
            }
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarRowHeight))
        }
        .buttonStyle(MenuBarItemButtonStyle(isFocused: isFocused))
        .accessibilityLabel(Text(verbatim: MenuBarRowAccessibility.label(
            of: row, now: now, bundle: bundle, locale: locale
        )))
    }

    private func nameLine(bundle: Bundle) -> some View {
        HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
            Text(verbatim: row.name)
                .uiFont(Typography.menuBarRowTitle)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            MenuBarStateChip(state: row.state)
            Spacer(minLength: 0)
            if let since = row.since {
                Text(verbatim: MenuBarRowText.time(since.duration(to: now), bundle: bundle, locale: locale))
                    .uiFont(Typography.menuBarRowDetail)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    private func contextLine(bundle: Bundle) -> some View {
        HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
            if let fraction = row.context?.fraction {
                MenuBarContextBar(fraction: fraction)
            }
            Text(verbatim: MenuBarRowText.secondLine(of: row, bundle: bundle, locale: locale))
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            Spacer(minLength: 0)
            if let branch = row.branch {
                branchText(branch)
            }
        }
    }

    /// The branch takes what the line's text leaves, at most `Layout.menuBarBranchMaxWidth` and at least
    /// `Layout.menuBarBranchMinWidth` (the activity, such as "Waiting: permission", matters more), always cut at its
    /// end.
    private func branchText(_ branch: String) -> some View {
        MenuBarCappedWidthLayout(
            minWidth: scale.length(Layout.menuBarBranchMinWidth), maxWidth: scale.length(Layout.menuBarBranchMaxWidth)
        ) {
            Text(verbatim: branch)
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.accentText)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}
