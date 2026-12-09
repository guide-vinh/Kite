import SwiftUI

/// A file-type SF Symbol (`FileTypeSymbol`) at `pointSize`, regular weight, in its tint role (`FileSymbolTint`), or
/// white on a focused selection (`isOnSelection`). Decorative: hidden from accessibility.
struct FileSymbolView: View {
    let symbol: FileTypeSymbol
    let pointSize: CGFloat
    /// The icon's square frame.
    let frameSize: CGFloat
    var isOnSelection = false
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: symbol.symbolName)
            .font(Typography.fileSymbol(pointSize: pointSize))
            .foregroundStyle(color)
            .frame(width: frameSize, height: frameSize)
            .accessibilityHidden(true)
    }

    private var color: Color {
        if isOnSelection {
            return palette.onSelection
        }
        return palette.asset(symbol.tint.asset)
    }
}
