import SwiftUI

/// The environment the Chat list's rows are drawn and measured in: row views live in `NSHostingView`s inside an
/// `NSTableView`, which do not inherit SwiftUI's environment, so the list passes these on. A change re-measures rows.
struct ChatRowEnvironment: Equatable {
    let palette: Palette
    let scale: UIScale
    let locale: Locale
    let codeFont: Font

    func apply(to row: some View) -> some View {
        row
            .environment(\.palette, palette)
            .environment(\.uiScale, scale)
            .environment(\.locale, locale)
            .tint(palette.accent)
    }
}
