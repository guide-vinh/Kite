import AppKit

/// Draws the status item's picture: the icon, then the usage in the menu bar's text. One template image, so the menu
/// bar tints it (light, dark, a tinted wallpaper, an inactive display) and the dimmed text keeps its lower opacity.
@MainActor
enum MenuBarStatusItemImage {
    /// The icon with `content`'s usage; the catalog's own image when there is none. `nil`: the asset is missing.
    static func make(_ content: MenuBarStatusItemContent) -> NSImage? {
        guard let icon = NSImage(named: content.image.rawValue) else {
            return nil
        }
        guard !content.segments.isEmpty else {
            return icon
        }
        let text = attributedText(content)
        let textSize = text.size()
        let iconSize = icon.size
        let size = NSSize(
            width: (iconSize.width + Layout.menuBarUsageGap + textSize.width).rounded(.up),
            height: max(iconSize.height, textSize.height.rounded(.up))
        )
        let image = NSImage(size: size, flipped: false) { _ in
            icon.draw(in: NSRect(
                x: 0, y: (size.height - iconSize.height) / 2, width: iconSize.width, height: iconSize.height
            ))
            text.draw(at: NSPoint(
                x: iconSize.width + Layout.menuBarUsageGap, y: (size.height - textSize.height) / 2
            ))
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func attributedText(_ content: MenuBarStatusItemContent) -> NSAttributedString {
        let text = NSMutableAttributedString()
        for segment in content.segments {
            let opacity = if content.isDimmed {
                Layout.menuBarUsageDimmedOpacity
            } else {
                segment.isBold ? 1 : Layout.menuBarUsageOpacity
            }
            text.append(NSAttributedString(string: segment.text, attributes: [
                .font: NSFont.monospacedDigitSystemFont(
                    ofSize: Layout.menuBarUsageFontSize, weight: segment.isBold ? .bold : .regular
                ),
                // A template's colour is the menu bar's; only the opacity counts.
                .foregroundColor: NSColor.black.withAlphaComponent(opacity),
            ]))
        }
        return text
    }
}
