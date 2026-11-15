import SwiftUI

/// Go to Line's card (⌘L): the Quick Open card (`QuickOpenCard`) with one field for `N` or `N:C`, and under it the
/// file's line range, a hint after Return on text that is not a line number, or, while the typed line is past the end,
/// that Return goes to the last line (both hints in `SunText`, UX2-55).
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
                .foregroundStyle(viewModel.hint.isWarning ? palette.sunText : palette.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, scale.length(Layout.popupRowContentInset))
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
        switch viewModel.hint {
        case .invalid:
            String(localized: "editor.goToLine.invalid", table: "Editor", bundle: bundle, locale: locale)
        case let .pastEnd(line):
            EditorText.goToLinePastEnd(line: line, lineCount: viewModel.lineCount, bundle: bundle, locale: locale)
        case .range:
            EditorText.goToLineRange(lineCount: viewModel.lineCount, bundle: bundle, locale: locale)
        }
    }
}
