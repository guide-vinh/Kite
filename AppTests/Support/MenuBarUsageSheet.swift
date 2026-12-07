import AppKit
@testable import Kite
import SwiftUI

/// The status item in every usage state, drawn by the app's own `MenuBarStatusItemImage`: at menu bar size among
/// neutral neighbours and enlarged, per icon state (`MenuBarUsageSnapshotTests`).
struct MenuBarUsageSheet: View {
    let language: String

    private static let icons: [(name: String, state: MenuBarIconState)] = [
        ("Idle", .idle), ("Working", .working), ("Attention", .attention),
    ]
    private static let samples: [(name: String, sample: AccountUsageSample)] = [
        ("Normal", .normal), ("Near 5 hours", .nearLimit), ("Old value", .stale), ("No data", .noData),
        ("Near the week", .weekNear), ("Near both", .bothNear), ("Near the week, old", .weekNearStale),
    ]
    private static let gap: CGFloat = 12
    private static let cellWidth: CGFloat = 250
    private static let barHeight: CGFloat = 24
    private static let zoom: CGFloat = 2

    var body: some View {
        Grid(horizontalSpacing: Self.gap, verticalSpacing: Self.gap * 2) {
            GridRow {
                Text(verbatim: "")
                ForEach(Self.icons, id: \.name) { Text(verbatim: $0.name) }
            }
            ForEach(Self.samples, id: \.name) { sample in
                GridRow {
                    Text(verbatim: sample.name).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Self.icons, id: \.name) { cell(sample.sample, icon: $0.state) }
                }
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Color(nsColor: .labelColor))
        .padding(Self.gap * 2)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func cell(_ sample: AccountUsageSample, icon: MenuBarIconState) -> some View {
        let locale = Locale(identifier: language)
        let image = MenuBarStatusItemImage.make(MenuBarStatusItemContent(
            state: icon, numbers: MenuBarUsageNumber.shown(of: sample.accounts), accessibilityLabel: "",
            text: MenuBarUsageText(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        )) ?? NSImage()
        return VStack(spacing: Self.gap / 2) {
            HStack(spacing: Self.gap) {
                Image(systemName: "magnifyingglass")
                picture(image, zoom: 1)
                Image(systemName: "wifi")
                Text(verbatim: "14:05").monospacedDigit()
            }
            .font(.system(size: 13))
            .frame(width: Self.cellWidth, height: Self.barHeight)
            .border(Color(nsColor: .separatorColor))
            picture(image, zoom: Self.zoom)
        }
    }

    private func picture(_ image: NSImage, zoom: CGFloat) -> some View {
        Image(nsImage: image)
            .renderingMode(.template)
            .resizable()
            .frame(width: image.size.width * zoom, height: image.size.height * zoom)
    }
}
