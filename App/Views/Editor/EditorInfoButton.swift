import SwiftUI

/// The Info button at the trailing end of the editor tab strip (shown while the active tab shows a text file): it
/// opens the selection's Get Info block in a popover and is disabled while there is no file detail to show.
struct EditorInfoButton: View {
    /// The Get Info content of the selection.
    let detail: FileDetailContent
    let icons: FileIconStore

    @State private var showsInfo = false

    @Environment(\.uiScale) private var scale
    var body: some View {
        Button {
            showsInfo.toggle()
        } label: {
            Image(systemName: SymbolName.editorInfo)
        }
        .buttonStyle(IconButtonStyle(surface: .panel, isOn: showsInfo))
        .accessibilityLabel(Text("editor.header.info", tableName: "Editor"))
        .help(Text("editor.header.info", tableName: "Editor"))
        .disabled(fileDetail == nil)
        .popover(isPresented: $showsInfo, arrowEdge: .bottom) {
            if let fileDetail {
                FileDetailView(detail: fileDetail, icons: icons)
                    .padding(scale.length(Layout.editorInfoPopoverPadding))
                    .frame(width: scale.length(Layout.editorInfoPopoverWidth))
            }
        }
    }

    private var fileDetail: FileDetail? {
        guard case let .item(detail) = detail else {
            return nil
        }
        return detail
    }
}
