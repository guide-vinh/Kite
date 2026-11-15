import SwiftUI

/// The Info button at the trailing end of the editor tab strip (shown while the active tab shows a text file): it
/// shows the selection's Get Info block in a card under it and is disabled while there is no file detail to show.
/// The card is an opaque level-3 card (`ContentBackground`, `PanelStroke`, `Layout.Radius.popover`) in a
/// non-activating panel (`ClickPanelAnchor`, UX1-11): the editor keeps the keyboard while it shows; a click elsewhere
/// closes it and still does what it does (places the caret); a click on the button or Esc closes it.
struct EditorInfoButton: View {
    /// The Get Info content of the selection.
    let detail: FileDetailContent
    let icons: FileIconStore

    @State private var showsInfo = false

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        Button {
            showsInfo.toggle()
        } label: {
            Image(systemName: SymbolName.editorInfo)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: isShown))
        .accessibilityLabel(Text("editor.header.info", tableName: "Editor"))
        .help(Text("editor.header.info", tableName: "Editor"))
        .disabled(fileDetail == nil)
        .background(ClickPanelAnchor(
            isPresented: isShown, gap: scale.length(Layout.editorInfoPanelGap), content: card, dismiss: dismiss
        ))
        .onChange(of: fileDetail == nil) { _, isEmpty in
            if isEmpty {
                showsInfo = false
            }
        }
    }

    private var isShown: Bool {
        showsInfo && fileDetail != nil
    }

    private func dismiss() {
        showsInfo = false
    }

    /// The card, with the environment it reads (it is hosted in its own panel).
    private var card: AnyView {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.popover, style: .continuous)
        return AnyView(
            Group {
                if let fileDetail {
                    FileDetailView(detail: fileDetail, icons: icons)
                        .padding(scale.length(Layout.editorInfoPopoverPadding))
                        .frame(width: scale.length(Layout.editorInfoPopoverWidth))
                }
            }
            .background(palette.contentBackground)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
            }
            .environment(\.uiScale, scale)
            .environment(\.palette, palette)
            .environment(\.locale, locale)
            .environment(\.sidebarTypography, typography)
        )
    }

    private var fileDetail: FileDetail? {
        guard case let .item(detail) = detail else {
            return nil
        }
        return detail
    }
}
