import SwiftUI

/// Go to Line's card (⌘L): the Quick Open card (`QuickOpenCard`) with one field for `N` or `N:C`, and under it the
/// file's line range, or a hint after Return on text that is not a line number.
struct GoToLineOverlay: View {
    let viewModel: GoToLineViewModel
    @Environment(\.palette) private var palette

    var body: some View {
        QuickOpenCard(accessibilityLabel: accessibilityLabel, dismiss: viewModel.dismiss) {
            HStack(spacing: Layout.spacingMedium) {
                Image(systemName: SymbolName.goToLine)
                    .font(Typography.body)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                QuickOpenField(
                    viewModel: viewModel,
                    placeholder: String(localized: "editor.goToLine.placeholder", table: "Editor"),
                    accessibilityLabel: accessibilityLabel
                )
            }
            .padding(.horizontal, Layout.spacingXLarge)
            .frame(height: Layout.quickOpenFieldHeight)
            Divider()
            Text(message)
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, minHeight: Layout.quickOpenMessageHeight)
        }
    }

    private var accessibilityLabel: String {
        String(localized: "editor.goToLine.accessibility", table: "Editor")
    }

    private var message: String {
        if viewModel.isInvalid {
            return String(localized: "editor.goToLine.invalid", table: "Editor")
        }
        return EditorText.goToLineRange(lineCount: viewModel.lineCount)
    }
}
