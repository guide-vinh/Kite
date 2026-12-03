import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Welcome's missing row, as drawn (brief 31 F13): the name's strongest pixel on `ContentBackground` reaches the text
/// target in every theme and mode. The guard's pairs (`UIContrastPairs`) measure tokens; only this reads the row.
@MainActor
struct RecentProjectMissingNameTests {
    private static let size = NSSize(width: 320, height: Layout.recentRowHeight.base)

    private func window(_ scope: ContrastScope) -> NSWindow {
        let store = FakeSettingsStore()
        store.set(scope.theme, for: AppSettings.appTheme)
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let item = RecentProjectItem(
            url: URL(filePath: "/Developer/MMMMMMMM", directoryHint: .isDirectory), isAvailable: false
        )
        let row = RecentProjectRowView(item: item, onOpen: {})
            .background(ThemedContentBackground())
            .appTheme(settings)
        return HostingWindowFactory.makeWindow(with: row, size: Self.size, appearance: scope.appearance)
    }

    /// Both surfaces of the row are in the guard, at the text target, for every theme and mode.
    @Test(arguments: ContrastScope.all)
    func theGuardCarriesTheName(scope: ContrastScope) throws {
        for name in [UIContrastPairs.welcomeMissingNameName, UIContrastPairs.welcomeMissingNameHighlightedName] {
            let pair = try #require(UIContrastPairs.all.first { $0.name == name })
            #expect(pair.threshold == WCAGContrast.text)
            #expect(try pair.ratio(in: scope) >= WCAGContrast.text, "\(name) [\(scope)]")
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: ContrastScope.all)
    func theNameReachesTheTextTarget(scope: ContrastScope) throws {
        let window = window(scope)
        defer { window.close() }
        let background = try UIContrastBackdrops.main(scope)
        let nameStart = Layout.recentRowPadding.base + Layout.recentAvatarSize.base + Layout.recentRowAvatarGap.base
        let pixels = PixelProbe.pixels(in: window) // One render; rows of the content view, top first.
        let scale = (CGFloat(pixels.count) / (Self.size.width * Self.size.height)).squareRoot()
        let width = Int(Self.size.width * scale), rowCount = Int(Self.size.height * scale)
        var strongest = 0.0
        for y in 0 ..< rowCount / 2 { // The name is the upper line; "Folder not found" is the lower one.
            for x in Int(nameStart * scale) ..< width {
                strongest = max(strongest, WCAGContrast.ratio(pixels[y * width + x], background))
            }
        }
        #expect(strongest >= WCAGContrast.text, "\(scope): \(strongest)")
    }
}

/// The surface Welcome's rows sit on.
private struct ThemedContentBackground: View {
    @Environment(\.palette) private var palette

    var body: some View {
        palette.contentBackground
    }
}
