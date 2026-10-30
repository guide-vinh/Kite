import SwiftUI

/// The editor's slim header: the file's icon and name, the unsaved-changes dot, the read-only / deleted notice, and
/// an Info button showing the file's Get Info block in a popover.
struct EditorHeaderView: View {
    let document: EditorDocument
    let detail: FileDetailContent
    let icons: FileIconStore

    @State private var showsInfo = false

    var body: some View {
        HStack(spacing: Layout.rowInnerSpacing) {
            FileIconView(
                source: .icon(FileIconSource.fileType(ofName: fileName)),
                size: Layout.mediumIconSize,
                store: icons,
                isOnSelection: false
            )
            Text(verbatim: fileName)
                .font(Typography.body)
                .foregroundStyle(Palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(Text(verbatim: document.url.path(percentEncoded: false)))
            if document.buffer.isDirty {
                dirtyDot
            }
            if let notice = document.headerNotice {
                noticeLabel(notice)
            }
            Spacer(minLength: Layout.spacingMedium)
            infoButton
        }
        .padding(.horizontal, Layout.spacingLarge)
        .frame(height: Layout.editorHeaderHeight)
        .background(Palette.contentBackground)
        .overlay(alignment: .bottom) {
            Palette.separator.frame(height: Layout.hairlineWidth)
        }
    }

    private var fileName: String {
        document.url.lastPathComponent
    }

    private var dirtyDot: some View {
        Circle()
            .fill(Palette.secondaryLabel)
            .frame(width: Layout.editorDirtyDotSize, height: Layout.editorDirtyDotSize)
            .accessibilityLabel(Text("editor.header.unsaved", tableName: "Editor"))
            .help(Text("editor.header.unsaved", tableName: "Editor"))
    }

    private func noticeLabel(_ notice: EditorNotice) -> some View {
        Label {
            Text(verbatim: notice.message())
                .lineLimit(1)
                .truncationMode(.tail)
        } icon: {
            Image(systemName: notice == .deletedOnDisk ? SymbolName.deletedOnDisk : SymbolName.readOnly)
        }
        .font(Typography.callout)
        .foregroundStyle(Palette.secondaryLabel)
    }

    private var infoButton: some View {
        Button {
            showsInfo.toggle()
        } label: {
            Image(systemName: SymbolName.editorInfo)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text("editor.header.info", tableName: "Editor"))
        .help(Text("editor.header.info", tableName: "Editor"))
        .disabled(fileDetail == nil)
        .popover(isPresented: $showsInfo, arrowEdge: .bottom) {
            if let fileDetail {
                FileDetailView(detail: fileDetail, icons: icons)
                    .padding(Layout.editorInfoPopoverPadding)
                    .frame(width: Layout.editorInfoPopoverWidth)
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
