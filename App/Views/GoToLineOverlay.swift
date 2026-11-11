import SwiftUI

/// Go to Line's card (⌘L): the Quick Open card (`QuickOpenCard`) with one field for `N` or `N:C`, and under it the
/// file's line range, or a hint after Return on text that is not a line number.
struct GoToLineOverlay: View {
    let viewModel: GoToLineViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        QuickOpenCard(accessibilityLabel: accessibilityLabel, dismiss: viewModel.dismiss) {
            PopupFieldRow(symbol: SymbolName.goToLine) {
                QuickOpenField(
                    viewModel: viewModel,
                    placeholder: String(
                        localized: "editor.goToLine.placeholder",
                        table: "Editor",
                        bundle: bundle,
                        locale: locale
                    ),
                    accessibilityLabel: accessibilityLabel
                )
            }
            Text(message)
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var accessibilityLabel: String {
        String(localized: "editor.goToLine.accessibility", table: "Editor", bundle: bundle, locale: locale)
    }

    private var message: String {
        if viewModel.isInvalid {
            return String(localized: "editor.goToLine.invalid", table: "Editor", bundle: bundle, locale: locale)
        }
        return EditorText.goToLineRange(lineCount: viewModel.lineCount, bundle: bundle, locale: locale)
    }
}
