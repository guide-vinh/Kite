import SwiftUI

/// An item's icon at `size`: a real system icon from the store (loaded off the main actor; a secondary `folder` or
/// `doc` symbol shows until it arrives), or the secondary symlink symbol. On a selected row (`isOnSelection`) the
/// symbols turn white; real icons keep their colours, as in Finder.
struct FileIconView: View {
    let source: FileIconSource
    let size: CGFloat
    let store: FileIconStore
    var isOnSelection = false
    @Environment(\.palette) private var palette

    var body: some View {
        content
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch source {
        case .symlinkSymbol:
            symbol(SymbolName.symlink)
        case let .icon(key):
            if let image = store.image(for: key) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                symbol(key == .folder ? SymbolName.folder : SymbolName.file)
                    .task(id: key) {
                        await store.load(key)
                    }
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(Typography.iconSymbol(fitting: size))
            .foregroundStyle(isOnSelection ? palette.onSelection : palette.secondaryLabel)
    }
}
