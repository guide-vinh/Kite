import SwiftUI

/// The create row (git spec §2): a `+` plate in `AccentSoft` / `AccentText`, "Create branch “name”" with the name in SF
/// Mono `AccentText`, and "from <current> · ⌘↩ to create and switch". Disabled at 0.45 while the name cannot be
/// created.
struct BranchCreateRowView: View {
    let row: BranchCreateRow
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.branchPopupRowGap)) {
            Image(systemName: SymbolName.branchCreate)
                .uiFont(Typography.branchRowGlyph)
                .foregroundStyle(isSelected ? palette.onSelection : palette.accentText)
                .frame(width: scale.length(Layout.popupIconPlateSize), height: scale.length(Layout.popupIconPlateSize))
                .background(
                    isSelected ? palette.onSelection.opacity(Layout.popupSelectedPlateOpacity) : palette.accentSoft,
                    in: RoundedRectangle(cornerRadius: Layout.Radius.row, style: .continuous)
                )
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .uiFont(Typography.branchRowName)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(verbatim: BranchPopupText.createSource(row.source, bundle: bundle, locale: locale))
                    .uiFont(Typography.branchRowDetail)
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.branchPopupRowHeight))
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .opacity(row.isEnabled ? Layout.fullOpacity : Layout.branchCreateDisabledOpacity)
        .help(Text(verbatim: BranchPopupText.createTitle(row.name, bundle: bundle, locale: locale)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: BranchPopupText.createTitle(row.name, bundle: bundle, locale: locale)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// The sentence with the name itself in SF Mono and the accent.
    private var title: AttributedString {
        var title = AttributedString(BranchPopupText.createTitle(row.name, bundle: bundle, locale: locale))
        if let range = title.range(of: row.name) {
            title[range].font = scale.font(Typography.branchCreateName)
            title[range].foregroundColor = isSelected ? palette.onSelection : palette.accentText
        }
        return title
    }

    /// The `.lproj` of the view's `\.locale`: the sentences follow it, not the process's language.
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
