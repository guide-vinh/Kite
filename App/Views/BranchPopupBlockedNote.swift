import SwiftUI

/// The branch popup's reason during a merge or rebase (UX2-43), above the rows it explains: a warning triangle in
/// `SunText` and the reason in label text on a `SunFill` plate, the same warm pair as the branch line's "Merging"
/// pill. Before, it was a secondary line under the list, read only after a row click did nothing.
struct BranchPopupBlockedNote: View {
    let text: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.branchPopupNoteGap)) {
            Image(systemName: SymbolName.branchBlocked)
                .uiFont(Typography.branchValidationGlyph)
                .foregroundStyle(palette.sunText)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .uiFont(Typography.branchValidation)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset) - scale.length(Layout.popupRowInset))
        .padding(.vertical, scale.length(Layout.branchPopupNoteVerticalPadding))
        .background(
            palette.sunFill,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
        .padding(.horizontal, scale.length(Layout.popupRowInset))
        .padding(.bottom, scale.length(Layout.branchPopupNoteVerticalPadding))
        .accessibilityElement(children: .combine)
    }
}
