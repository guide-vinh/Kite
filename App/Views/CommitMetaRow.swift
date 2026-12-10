import SwiftUI

/// The field's bottom row (git spec §6): on the left "Amending a1b2c3d" in `SunText` with Amend on (the hint is the
/// field's placeholder now, UX2-25); on the right the counter, coloured by `CommitMessageMetrics.tier`.
struct CommitMetaRow: View {
    let viewModel: CommitViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: scale.length(Layout.commitLineGap)) {
            leading
            Spacer(minLength: 0)
            counter
        }
    }

    @ViewBuilder private var leading: some View {
        if let amended = viewModel.amend.amended {
            CommitAmendingLabel(shortOID: amended.shortOID)
        }
    }

    private var counter: some View {
        let metrics = viewModel.metrics
        let text = GitCommitText.counter(metrics.length, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return Text(verbatim: text)
            .uiFont(metrics.tier == .within ? Typography.commitCounter : Typography.commitCounterOver)
            .foregroundStyle(color(of: metrics.tier))
            .lineLimit(1)
            .fixedSize()
    }

    private func color(of tier: CommitMessageMetrics.Tier) -> Color {
        switch tier {
        case .within: palette.secondaryLabel
        case .long: palette.asset(.commitLengthWarn)
        case .tooLong: palette.asset(.commitLengthOver)
        }
    }
}
