import AppKit
@testable import Kite
import SwiftUI

/// The README's menu bar shot (`ReadmeMenuBarSnapshotTests`): a desktop with the right part of a macOS menu bar
/// (neutral system items drawn from SF Symbols and a clock in the system menu bar font) and Kite's status item in its
/// open, highlighted state, drawn from the app's own template image (`icon`, the real `MenuBarIconState`'s asset). The
/// real panel (`panel`) hangs under the item where `MenuBarPanelPlacement` puts it, with a shadow standing in for the
/// panel window's own (a window capture does not draw it). The bar's height is the system status bar's thickness.
struct ReadmeMenuBarScene: View {
    let icon: ImageAssetName
    let panelSize: CGSize
    let panel: AnyView

    /// Room around the panel for its shadow, and the panel's distance from the scene's left edge.
    static let sceneMargin: CGFloat = 28
    private static let itemWidth: CGFloat = 30
    private static let clockPadding: CGFloat = 8
    private static let trailingPadding: CGFloat = 8
    private static let highlightInset: CGFloat = 3
    private static let barOpacity: Double = 0.45
    private static let desktopTint: Double = 0.28
    private static let shadowOpacity: Double = 0.28
    private static let shadowRadius: CGFloat = 14
    private static let shadowOffset: CGFloat = 6

    /// The neutral system items right of Kite's: battery, Wi-Fi, Spotlight, Control Center.
    private static let systemSymbols = ["battery.100percent", "wifi", "magnifyingglass", "switch.2"]
    static let clock = "Wed 9:41"

    private var barHeight: CGFloat {
        NSStatusBar.system.thickness
    }

    private var menuBarFont: NSFont {
        NSFont.menuBarFont(ofSize: 0)
    }

    /// Kite's item: square, centred over the panel's middle (placed `sceneMargin` in from the left edge).
    private var itemRect: CGRect {
        let midX = Self.sceneMargin + panelSize.width / 2
        return CGRect(x: midX - barHeight / 2, y: 0, width: barHeight, height: barHeight)
    }

    private var clockWidth: CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [.font: menuBarFont]
        return ceil((Self.clock as NSString).size(withAttributes: attributes).width) + 2 * Self.clockPadding
    }

    /// The scene's size: the bar's items end `trailingPadding` from the right; the panel and its shadow fit below.
    var size: CGSize {
        let width = itemRect.maxX + CGFloat(Self.systemSymbols.count) * Self.itemWidth + clockWidth
            + Self.trailingPadding
        let height = barHeight + Layout.menuBarPanelGap + panelSize.height + Self.sceneMargin
        return CGSize(width: max(width, panelSize.width + 2 * Self.sceneMargin), height: height)
    }

    /// The panel's frame from the app's own placement, in the scene's top-left coordinates.
    private var panelFrame: CGRect {
        let screen = CGRect(origin: .zero, size: size)
        let item = CGRect(x: itemRect.minX, y: size.height - barHeight, width: barHeight, height: barHeight)
        let frame = MenuBarPanelPlacement.frame(size: panelSize, below: item, screen: screen)
        return CGRect(x: frame.minX, y: size.height - frame.maxY, width: frame.width, height: frame.height)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            desktop
            bar
            panel
                .shadow(
                    color: Color.black.opacity(Self.shadowOpacity), radius: Self.shadowRadius, y: Self.shadowOffset
                )
                .offset(x: panelFrame.minX, y: panelFrame.minY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var desktop: some View {
        LinearGradient(
            colors: [
                Color(nsColor: .systemTeal).opacity(Self.desktopTint),
                Color(nsColor: .systemIndigo).opacity(Self.desktopTint),
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var bar: some View {
        ZStack(alignment: .topLeading) {
            Color(nsColor: .windowBackgroundColor).opacity(Self.barOpacity)
            kiteItem
                .offset(x: itemRect.minX)
            HStack(spacing: 0) {
                ForEach(Self.systemSymbols, id: \.self) { symbol in
                    Image(systemName: symbol)
                        .font(Font(menuBarFont))
                        .frame(width: Self.itemWidth, height: barHeight)
                }
                Text(verbatim: Self.clock)
                    .font(Font(menuBarFont))
                    .frame(width: clockWidth, height: barHeight)
            }
            .offset(x: itemRect.maxX)
        }
        .foregroundStyle(Color(nsColor: .labelColor))
        .frame(width: size.width, height: barHeight, alignment: .topLeading)
    }

    /// Kite's item, open: the highlight behind the app's own template image in the bar's label colour.
    private var kiteItem: some View {
        ZStack {
            Capsule()
                .fill(Color(nsColor: .quaternaryLabelColor))
                .padding(.vertical, Self.highlightInset)
            if let image = NSImage(named: icon.rawValue) {
                Image(nsImage: image)
                    .renderingMode(.template)
                    .foregroundStyle(Color(nsColor: .labelColor))
            }
        }
        .frame(width: barHeight, height: barHeight)
    }
}
