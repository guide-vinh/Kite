import SwiftUI

/// A dismissible banner showing a localized error message.
struct ErrorBannerView: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.bannerSpacing) {
            Image(systemName: SymbolName.error)
                .foregroundStyle(Color(nsColor: .systemRed))
                .accessibilityHidden(true)
            Text(verbatim: message)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: SymbolName.dismiss)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("error.dismiss"))
            .help(Text("error.dismiss"))
        }
        .padding(Layout.bannerPadding)
        .background(Color(nsColor: .systemRed).opacity(Layout.bannerTintOpacity))
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Layout.bannerCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.bannerCornerRadius)
                .strokeBorder(Color(nsColor: .separatorColor))
        }
        .frame(maxWidth: Layout.bannerMaxWidth)
        .padding(Layout.bannerOuterPadding)
    }
}
