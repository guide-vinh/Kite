import SwiftUI

/// The main area's Get Info block, centered in the pane: `FileInfoGridView` at the pane's width minus padding, at most
/// `Layout.fileInfoMaxWidth`; it shrinks with a narrow pane.
struct FileInfoBlockView: View {
    let icon: FileIconSource
    let icons: FileIconStore
    let name: String
    let path: String
    var details: [(key: Text, value: Text)] = []

    var body: some View {
        FileInfoGridView(icon: icon, icons: icons, name: name, path: path, details: details)
            .frame(maxWidth: Layout.fileInfoMaxWidth)
            .padding(Layout.spacingXLarge)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.contentBackground)
    }
}
