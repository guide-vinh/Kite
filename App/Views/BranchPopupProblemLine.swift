import SwiftUI

/// A line under the create row (git spec §2): `exclamationmark.circle` and 11 pt `StatusDeletedText`, for a name that
/// cannot be created.
struct BranchPopupProblemLine: View {
    let text: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.branchPopupNoteGap)) {
            Image(systemName: SymbolName.branchProblem)
                .uiFont(Typography.branchValidationGlyph)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .uiFont(Typography.branchValidation)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(palette.asset(.statusDeletedText))
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .padding(.vertical, scale.length(Layout.branchPopupNoteVerticalPadding))
    }
}
