import AppKit
import CoreKit

/// The find bar as a Floating Glass level-3 card (round 3), like the app's Search Everywhere and Find in Files popups:
/// the card fill with a 1 pt inner edge at radius 12 (drawn in `draw(_:)`), a tight contact shadow and a wide ambient
/// shadow (two shadow-only layers whose masks keep them outside the card). Without app colours (`colors == nil`) it is
/// drawn in the system's semantic colours (`windowBackgroundColor`, `separatorColor`) with no shadow.
extension TerminalFindBar {
    /// The fill: the theme's card colour, or the window background.
    var cardFillColor: NSColor {
        colors.map { TerminalThemeMapping.nsColor($0.fill) } ?? .windowBackgroundColor
    }

    /// The 1 pt inner edge: the theme's panel stroke, or the separator.
    var cardStrokeColor: NSColor {
        colors.map { TerminalThemeMapping.nsColor($0.stroke) } ?? .separatorColor
    }

    /// Makes the bar layer-backed and adds the shadow layers (under the controls' layers).
    func installCard() {
        wantsLayer = true
        layer?.insertSublayer(ambientShadowLayer, at: 0)
        layer?.insertSublayer(contactShadowLayer, at: 0)
        applyCardStyle()
    }

    /// Paints the card's fill and its inner edge on the bar's bounds.
    func drawCard() {
        let inset = TerminalFindLayout.barBorderWidth / 2
        let radius = TerminalFindLayout.barCornerRadius
        let fill = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        cardFillColor.setFill()
        fill.fill()
        let edge = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius - inset, yRadius: radius - inset
        )
        cardStrokeColor.setStroke()
        edge.lineWidth = TerminalFindLayout.barBorderWidth
        edge.stroke()
    }

    /// Lays the shadows out on the bar's bounds, resolves the match count's and the shadows' colours in the bar's
    /// appearance, and repaints the card.
    func applyCardStyle() {
        let radius = TerminalFindLayout.barCornerRadius
        let card = CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            matchLabel.textColor = colors.map { TerminalThemeMapping.nsColor($0.secondaryText) }
                ?? .secondaryLabelColor
            Self.cast(
                on: contactShadowLayer, card: card, bounds: bounds, color: colors?.contactShadow,
                radius: TerminalFindLayout.contactShadowRadius, offsetY: TerminalFindLayout.contactShadowOffsetY
            )
            Self.cast(
                on: ambientShadowLayer, card: card, bounds: bounds, color: colors?.ambientShadow,
                radius: TerminalFindLayout.ambientShadowRadius, offsetY: TerminalFindLayout.ambientShadowOffsetY
            )
        }
        CATransaction.commit()
        needsDisplay = true
    }

    /// A shadow of `color` (its alpha is the shadow's; none without one) along `card`, `offsetY` points down, masked
    /// to the area outside the card.
    private static func cast(
        on layer: CALayer, card: CGPath, bounds: CGRect, color: TerminalColor?, radius: CGFloat, offsetY: CGFloat
    ) {
        layer.frame = bounds
        layer.shadowPath = card
        layer.shadowColor = color.map { TerminalThemeMapping.nsColor($0).cgColor } ?? NSColor.clear.cgColor
        layer.shadowOpacity = TerminalFindLayout.shadowOpacity
        layer.shadowRadius = radius
        layer.shadowOffset = CGSize(width: 0, height: -offsetY)
        let reach = radius * TerminalFindLayout.shadowMaskReach + offsetY
        let outside = CGMutablePath()
        outside.addRect(bounds.insetBy(dx: -reach, dy: -reach))
        outside.addPath(card)
        let mask = (layer.mask as? CAShapeLayer) ?? CAShapeLayer()
        mask.path = outside
        mask.fillRule = .evenOdd
        layer.mask = mask
    }
}
