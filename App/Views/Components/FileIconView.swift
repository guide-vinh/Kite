import SwiftUI

/// An item's icon at `size`: a real system icon from the store (loaded off the main actor; the `doc` symbol shows
/// until it arrives), or the accent `folder` / secondary symlink symbol. On a selected row (`isOnSelection`) the
/// symbols turn white; real icons keep their colours, as in Finder.
struct FileIconView: View {
    let source: FileIconSource
    let size: CGFloat
    let store: FileIconStore
    var isOnSelection = false

    var body: some View {
        content
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch source {
        case .folderSymbol:
            symbol(SymbolName.folder, color: Palette.accent)
        case .symlinkSymbol:
            symbol(SymbolName.symlink, color: Palette.secondaryLabel)
        case let .icon(key):
            if let image = store.image(for: key) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                symbol(SymbolName.file, color: Palette.secondaryLabel)
                    .task(id: key) {
                        await store.load(key)
                    }
            }
        }
    }

    private func symbol(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(Typography.iconSymbol(fitting: size))
            .foregroundStyle(isOnSelection ? Palette.onSelection : color)
    }
}
