import SwiftUI

/// "No branch matches “q”" and, when ↩ can create it, "Press ↩ to create it from <current>." (git spec §2). `source` is
/// `nil` when the name cannot be created.
struct BranchPopupEmptyView: View {
    let query: String
    let source: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: BranchPopupText.emptyTitle(query, bundle: bundle, locale: locale))
                .uiFont(Typography.branchEmptyTitle)
                .foregroundStyle(palette.label)
                .truncationMode(.middle)
            if let source {
                Text(verbatim: BranchPopupText.emptyMessage(source, bundle: bundle, locale: locale))
                    .uiFont(Typography.branchEmptyMessage)
                    .foregroundStyle(palette.secondaryLabel)
                    .truncationMode(.middle)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(maxWidth: .infinity, minHeight: scale.length(Layout.branchPopupEmptyHeight))
    }

    /// The `.lproj` of the view's `\.locale`: the sentences follow it, not the process's language.
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
