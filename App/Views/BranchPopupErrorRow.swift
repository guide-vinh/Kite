import SwiftUI

/// The row that says the branches could not be listed (git spec §2): `ErrorBannerBackground`, radius 8, the message in
/// 11.5 `Label` and a Retry link in `AccentText`. The list stays under it. The message is the only way the user learns
/// what to do, so it always shows whole: as tall as its lines, or the list beside it would take the height it needs.
struct BranchPopupErrorRow: View {
    let message: String
    let retry: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.popupCardFrameProbe) private var probe

    var body: some View {
        HStack(spacing: scale.length(Layout.branchPopupNoteGap)) {
            Image(systemName: SymbolName.branchProblem)
                .uiFont(Typography.branchValidationGlyph)
                .foregroundStyle(palette.asset(.statusDeletedText))
                .accessibilityHidden(true)
            Text(verbatim: message)
                .uiFont(Typography.branchEmptyMessage)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { probe?.placedErrorMessage($0) }
            Spacer(minLength: scale.length(Layout.spacingMedium))
            Button(action: retry) {
                Text("git.branch.retry", tableName: "Git")
                    .uiFont(Typography.branchRetry)
                    .foregroundStyle(palette.accentText)
            }
            .buttonStyle(.plain)
        }
        .padding(scale.length(Layout.branchPopupErrorPadding))
        .background(
            palette.errorBannerBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
        .padding(.horizontal, scale.length(Layout.popupRowInset))
        .padding(.bottom, scale.length(Layout.popupRowInset))
    }
}
