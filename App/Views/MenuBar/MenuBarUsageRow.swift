import SwiftUI

/// One limit window in the menu bar panel: its name, a bar, the percentage (with the warning triangle near the limit)
/// and when it resets. The bar has the context bar's colours; an old value is drawn in the secondary colour, unless it
/// is near its limit: within a window usage only grows, so that warning still holds.
struct MenuBarUsageRow: View {
    let window: MenuBarUsageWindow
    let isStale: Bool
    let text: MenuBarUsageText
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
            Text(verbatim: text.title(window.kind))
                .foregroundStyle(palette.label)
                .frame(width: scale.length(Layout.menuBarUsageTitleWidth), alignment: .leading)
            bar
            percent
                .frame(width: scale.length(Layout.menuBarUsagePercentWidth), alignment: .trailing)
            Text(verbatim: text.reset(window))
                .foregroundStyle(palette.secondaryLabel)
                .monospacedDigit()
                .frame(width: scale.length(Layout.menuBarUsageResetWidth), alignment: .trailing)
        }
        .uiFont(Typography.menuBarRowDetail)
        .lineLimit(1)
        .frame(height: scale.length(Layout.menuBarUsageRowHeight))
    }

    private var isQuiet: Bool {
        window.percent == nil || (isStale && !window.isNearLimit)
    }

    private var levelColor: Color {
        palette.asset(MenuBarContextLevel(fraction: window.fraction).fill)
    }

    private var bar: some View {
        Capsule()
            .fill(palette.separator)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(isQuiet ? palette.secondaryLabel : levelColor)
                        .frame(width: proxy.size.width * window.fraction)
                }
            }
            .frame(height: scale.length(Layout.menuBarContextBarHeight))
    }

    private var percent: some View {
        HStack(spacing: scale.length(Layout.menuBarNearWindowGlyphGap)) {
            if window.isNearLimit {
                Image(systemName: SymbolName.menuBarNearWindow)
            }
            Text(verbatim: text.percent(window))
                .monospacedDigit()
        }
        .uiFont(Typography.menuBarNearWindow)
        .foregroundStyle(percentColor)
    }

    private var percentColor: Color {
        if isQuiet {
            return palette.secondaryLabel
        }
        return window.isNearLimit ? levelColor : palette.label
    }
}
