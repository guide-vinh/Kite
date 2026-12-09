import CoreKit
import SwiftUI

/// A tool row's line: the chevron and the name toggle the details; the summary opens its file when it is a link.
struct ChatToolCallLine: View {
    let presentation: ChatToolPresentation
    let link: ChatFileLink?
    let isExpanded: Bool
    let codeFont: Font
    let toggle: () -> Void
    let open: (ChatFileLink) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatToolSpacing)) {
            Button(action: toggle) {
                HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatToolSpacing)) {
                    Image(systemName: isExpanded ? SymbolName.chatChevronExpanded : SymbolName.chatChevronCollapsed)
                        .frame(width: scale.length(Layout.chatToolChevronWidth))
                        .foregroundStyle(palette.secondaryLabel)
                    Image(systemName: presentation.symbol)
                        .frame(width: scale.length(Layout.chatToolIconWidth))
                        .foregroundStyle(palette.secondaryLabel)
                    Text(verbatim: presentation.name)
                        .uiFont(Typography.chatToolName)
                        .foregroundStyle(palette.label)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isExpanded ? [.isSelected] : [])
            summary
            Spacer(minLength: scale.length(Layout.chatToolSpacing))
            trailing
        }
    }

    @ViewBuilder private var summary: some View {
        if let link {
            Button {
                open(link)
            } label: {
                Text(verbatim: presentation.summary)
                    .font(codeFont)
                    .foregroundStyle(palette.accentText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .help(link.url.path(percentEncoded: false))
        } else if !presentation.summary.isEmpty {
            Text(verbatim: presentation.summary)
                .font(codeFont)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }

    @ViewBuilder private var trailing: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Group {
            switch presentation.trailing {
            case .none:
                EmptyView()
            case .running:
                Text(verbatim: ChatText.running(bundle: bundle, locale: locale))
            case let .patch(added, removed):
                Text(verbatim: "+\(added) −\(removed)")
                    .monospacedDigit()
            case let .images(count, bytes):
                Text(verbatim: ChatText.images(count, bytes: bytes, bundle: bundle, locale: locale))
            case .error:
                Label(ChatText.failed(bundle: bundle, locale: locale), systemImage: SymbolName.chatStatusError)
                    .foregroundStyle(palette.systemRed)
            case .interrupted:
                Label(
                    ChatText.interrupted(bundle: bundle, locale: locale),
                    systemImage: SymbolName.chatStatusInterrupted
                )
            }
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.secondaryLabel)
        .fixedSize()
    }
}
