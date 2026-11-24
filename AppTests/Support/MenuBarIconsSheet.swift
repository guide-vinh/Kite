import AppKit
@testable import Kite
import SwiftUI

/// The three menu bar icons (step 51) from the asset catalog, as template images in the label colour: each at its
/// menu bar size and at 4×, so the drawing can be judged (`MenuBarPanelSnapshotTests.icons`).
struct MenuBarIconsSheet: View {
    private static let zoom: CGFloat = 4
    private static let gap: CGFloat = 16

    var body: some View {
        HStack(alignment: .bottom, spacing: Self.gap) {
            ForEach(ImageAssetName.allCases, id: \.self) { name in
                VStack(spacing: Self.gap) {
                    icon(name, zoom: 1)
                    icon(name, zoom: Self.zoom)
                }
            }
        }
    }

    @ViewBuilder private func icon(_ name: ImageAssetName, zoom: CGFloat) -> some View {
        if let image = NSImage(named: name.rawValue) {
            Image(nsImage: image)
                .renderingMode(.template)
                .resizable()
                .foregroundStyle(Color(nsColor: .labelColor))
                .frame(width: image.size.width * zoom, height: image.size.height * zoom)
        } else {
            Text(verbatim: "missing \(name.rawValue)")
        }
    }
}
