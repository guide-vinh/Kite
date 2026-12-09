import AppKit
import EditorKit
import SwiftUI

/// The rendered Markdown of a tab (FR-EDIT-35, FR-EDIT-36): the blocks in a lazy scrolling column on the editor's
/// background, selectable text, links handled by the preview (`MarkdownPreviewViewModel+Links`: a project file opens
/// in Kite, `#anchor` scrolls here, `http`/`https`/`mailto` ask first in an alert). Over the size limit a notice
/// shows instead. Code is in the editor's font and size.
struct MarkdownPreviewView: View {
    let preview: MarkdownPreviewViewModel

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.contentBackground)
            .environment(\.openURL, OpenURLAction { url in
                preview.linkClicked(url)
                return .handled
            })
            .alert(
                preview.externalLinkPrompt?.title(bundle: bundle, locale: locale) ?? "",
                isPresented: isPromptShown,
                presenting: preview.externalLinkPrompt
            ) { _ in
                Button(String(localized: "preview.link.open", table: "Preview", bundle: bundle, locale: locale)) {
                    preview.confirmExternalLink()
                }
                Button(
                    String(localized: "preview.link.cancel", table: "Preview", bundle: bundle, locale: locale),
                    role: .cancel
                ) {
                    preview.cancelExternalLink()
                }
            } message: { prompt in
                Text(verbatim: prompt.message)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("preview.markdown.label", tableName: "Preview"))
    }

    @ViewBuilder private var content: some View {
        switch preview.content {
        case .waiting:
            Color.clear
        case .tooLarge:
            VStack(spacing: 0) {
                BannerView(style: .notice(palette), message: Text(verbatim: tooLargeMessage))
                Spacer()
            }
        case let .blocks(blocks, _):
            blockList(MarkdownBlockRow.rows(blocks))
        }
    }

    private func blockList(_ rows: [MarkdownBlockRow]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: scale.length(Layout.markdownBlockSpacing)) {
                    ForEach(rows) { row in
                        MarkdownBlockView(block: row.block, preview: preview, codeFont: codeFont)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(scale.length(Layout.markdownPreviewPadding))
                .foregroundStyle(palette.label)
                .textSelection(.enabled)
            }
            .onChange(of: preview.scrollRequest) { _, anchor in
                guard let anchor else { return }
                proxy.scrollTo(MarkdownBlockRow.id(anchor: anchor), anchor: .top)
                preview.scrollRequest = nil
            }
        }
    }

    private var isPromptShown: Binding<Bool> {
        Binding(
            get: { preview.externalLinkPrompt != nil },
            set: { isShown in
                if !isShown {
                    preview.cancelExternalLink()
                }
            }
        )
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var tooLargeMessage: String {
        let limit = Int64(Limits.maxMarkdownPreviewSize).formatted(.byteCount(style: .file).locale(locale))
        return String(
            localized: "preview.markdown.tooLarge", defaultValue: "Larger than \(limit) — not previewed",
            table: "Preview", bundle: bundle, locale: locale
        )
    }

    /// The editor's font at the editor's size (the terminal font family, as the editor uses).
    private var codeFont: Font {
        let appearance = preview.editor.appearance
        let size = appearance.editorFontSize
        let font = appearance.terminalFontName.flatMap { NSFont(name: $0, size: size) }
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return Font(font)
    }
}
