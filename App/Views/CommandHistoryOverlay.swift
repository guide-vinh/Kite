import CoreKit
import SwiftUI

/// The Command History card (brief 49 Peer 2, FR-TERM-21) on the terminal panel, just under its header and at most the
/// panel's width (`CommandHistoryCardGeometry`, UX2-06; Quick Open's place while the panel is not measured), in the
/// Quick Open card (`QuickOpenCard`): the filter field (⌘⌫ forgets the selected command), a note when no new command
/// can come,
/// then the commands (`CommandHistoryResults`) or the card's message (empty, no match, why none can come, or the
/// history's error with Clear History…), and the footer (`CommandHistoryFooter`). Colours come from the palette.
struct CommandHistoryOverlay: View {
    let viewModel: CommandHistoryViewModel
    /// The terminal font's family (Settings → Terminal); `nil`: the system monospaced font.
    let fontName: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    /// The notice row's measured height (it wraps at large text sizes and in Vietnamese), counted in the card's place.
    @State private var noticeHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            card(placement(in: proxy.size))
        }
        .ignoresSafeArea()
    }

    private func card(_ placement: PopupCardPlacement) -> some View {
        QuickOpenCard(accessibilityLabel: title, placement: placement, dismiss: viewModel.dismiss) {
            field
            if let notice = viewModel.listNotice {
                CommandHistoryNoteRow(text: CommandHistoryText.notice(notice, bundle: bundle, locale: locale))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        noticeHeight = height
                    }
            }
            if let message = viewModel.message {
                messageView(message)
            } else if !viewModel.rows.isEmpty {
                CommandHistoryResults(viewModel: viewModel, fontName: fontName, room: placement.maxHeight)
            }
            CommandHistoryFooter(clear: footerClear)
        }
    }

    /// The footer's Clear History… action, `nil` when it offers none (UX2-07, UX2-08).
    private var footerClear: (@MainActor () -> Void)? {
        guard viewModel.footerOffersClear else {
            return nil
        }
        return { [viewModel] in viewModel.requestClear() }
    }

    /// Read at every layout of the window, so a resize while the card is open keeps it on the panel. The notice row,
    /// when one shows, is taken from the list's room, so the footer stays inside the window (RV1 R1).
    private func placement(in window: CGSize) -> PopupCardPlacement {
        let rows = scale.length(Layout.quickOpenRowHeight) * Layout.commandHistoryMinimumVisibleRows
        return CommandHistoryCardGeometry(
            window: window,
            panel: viewModel.panelFrameProvider?(),
            preferredWidth: scale.length(Layout.quickOpenWidth),
            headerHeight: scale.length(Layout.terminalHeaderHeight),
            fixedHeight: PopupGeometry.fixedHeight(scale: scale),
            noticeHeight: viewModel.listNotice == nil ? 0 : noticeHeight,
            minimumListHeight: rows + 2 * scale.length(Layout.popupRowInset),
            fallbackTop: Layout.popupTopFromWindowTop,
            edgeMargin: Layout.popupHorizontalWindowMargin
        ).placement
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
