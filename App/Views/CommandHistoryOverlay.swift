import CoreKit
import SwiftUI

/// The Command History card (brief 49 Peer 2, FR-TERM-21) at the top centre of the project window, in the Quick Open
/// card (`QuickOpenCard`): the filter field (⌘⌫ forgets the selected command), a note when no new command can come,
/// then the commands (`CommandHistoryResults`) or the card's message (empty, no match, why none can come, or the
/// history's error with Clear History…), and the footer (`CommandHistoryFooter`). Colours come from the palette.
struct CommandHistoryOverlay: View {
    let viewModel: CommandHistoryViewModel
    /// The terminal font's family (Settings → Terminal); `nil`: the system monospaced font.
    let fontName: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        QuickOpenCard(accessibilityLabel: title, dismiss: viewModel.dismiss) {
            field
            if let notice = viewModel.listNotice {
                CommandHistoryNoteRow(text: CommandHistoryText.notice(notice, bundle: bundle, locale: locale))
            }
            if let message = viewModel.message {
                messageView(message)
            } else if !viewModel.rows.isEmpty {
                CommandHistoryResults(viewModel: viewModel, fontName: fontName)
            }
            CommandHistoryFooter(clear: viewModel.requestClear)
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var title: String {
        CommandHistoryText.title(bundle: bundle, locale: locale)
    }

    private var field: some View {
        PopupFieldRow(symbol: SymbolName.commandHistory) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: CommandHistoryText.placeholder(bundle: bundle, locale: locale),
                accessibilityLabel: title,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                },
                claimsCommandDelete: true
            )
        }
    }

    private func messageView(_ message: CommandHistoryMessage) -> some View {
        VStack(spacing: scale.length(Layout.spacingMedium)) {
            Text(verbatim: CommandHistoryText.message(message, bundle: bundle, locale: locale))
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if case .error = message {
                Button(CommandHistoryText.clearButton(bundle: bundle, locale: locale), action: viewModel.requestClear)
            }
        }
        .padding(.horizontal, scale.length(Layout.spacingXLarge))
        .padding(.vertical, scale.length(Layout.spacingMedium))
        .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
    }
}
