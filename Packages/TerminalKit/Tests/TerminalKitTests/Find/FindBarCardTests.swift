import AppKit
import CoreKit
@testable import TerminalKit
import Testing

/// Round 3 item 4: Kite's own engine draws its find bar as the level-3 card in the theme's card colours
/// (`TerminalTheme.findBar`): fill and 1 pt inner edge at radius 12 (drawn, so a capture shows them), the contact and
/// ambient shadows on shadow-only layers masked to outside the card, and the match count in the theme's secondary
/// text. Without colours it falls back to the system's semantic colours and casts no shadow. The colours reach the bar
/// from the session's theme, before or after the bar is first shown.
@MainActor
struct FindBarCardTests {
    static let colors = TerminalFindBarColors(
        fill: TerminalColor(rgb: 0xE8F0FA),
        stroke: TerminalColor(rgb: 0x0A1A2A, alpha: 0.12),
        contactShadow: TerminalColor(rgb: 0x000000, alpha: 0.10),
        ambientShadow: TerminalColor(rgb: 0x0A1A2A, alpha: 0.18),
        secondaryText: TerminalColor(rgb: 0x5D6B7A)
    )
    private static let size = NSSize(width: 360, height: 34)

    private static func cg(_ color: TerminalColor) -> CGColor {
        TerminalThemeMapping.nsColor(color).cgColor
    }

    private static func bar(colors: TerminalFindBarColors?) -> TerminalFindBar {
        let bar = TerminalFindBar(frame: NSRect(origin: .zero, size: size))
        bar.appearance = NSAppearance(named: .aqua)
        bar.colors = colors
        bar.layoutSubtreeIfNeeded()
        bar.applyCardStyle()
        return bar
    }

    /// The colour the bar paints at `point` (points from its top left), captured as a window would draw it.
    private static func pixel(of bar: NSView, at point: CGPoint) throws -> NSColor {
        let rep = try #require(bar.bitmapImageRepForCachingDisplay(in: bar.bounds))
        bar.cacheDisplay(in: bar.bounds, to: rep)
        let factor = CGFloat(rep.pixelsWide) / bar.bounds.width
        return try #require(rep.colorAt(x: Int(point.x * factor), y: Int(point.y * factor))?.usingColorSpace(.sRGB))
    }

    private static func close(_ lhs: NSColor, _ rhs: NSColor) -> Bool {
        let tolerance = 3.0 / 255
        return abs(lhs.redComponent - rhs.redComponent) <= tolerance
            && abs(lhs.greenComponent - rhs.greenComponent) <= tolerance
            && abs(lhs.blueComponent - rhs.blueComponent) <= tolerance
    }

    @Test(.tags(.rendering), .runsRendering) func themedBarPaintsTheCardFill() throws {
        let bar = Self.bar(colors: Self.colors)
        #expect(bar.cardFillColor == TerminalThemeMapping.nsColor(Self.colors.fill))
        #expect(bar.cardStrokeColor == TerminalThemeMapping.nsColor(Self.colors.stroke))
        // Inside the card, in the padding above the controls.
        let probe = CGPoint(x: Self.size.width / 2, y: TerminalFindLayout.barVerticalPadding / 2 + 1)
        let inside = try Self.pixel(of: bar, at: probe)
        let fill = try #require(TerminalThemeMapping.nsColor(Self.colors.fill).usingColorSpace(.sRGB))
        #expect(Self.close(inside, fill), "\(inside) vs \(fill)")
        #expect(bar.matchLabel.textColor == TerminalThemeMapping.nsColor(Self.colors.secondaryText))
    }

    @Test func themedBarCastsBothShadowsOutsideTheCard() throws {
        let bar = Self.bar(colors: Self.colors)
        let contact = bar.contactShadowLayer
        let ambient = bar.ambientShadowLayer
        #expect(contact.superlayer === bar.layer && ambient.superlayer === bar.layer)
        #expect(contact.shadowColor == Self.cg(Self.colors.contactShadow))
        #expect(contact.shadowRadius == TerminalFindLayout.contactShadowRadius)
        #expect(contact.shadowOffset.height == -TerminalFindLayout.contactShadowOffsetY)
        #expect(ambient.shadowColor == Self.cg(Self.colors.ambientShadow))
        #expect(ambient.shadowRadius == TerminalFindLayout.ambientShadowRadius)
        #expect(ambient.shadowOffset.height == -TerminalFindLayout.ambientShadowOffsetY)
        #expect(ambient.shadowPath?.boundingBox == bar.bounds)
        // The mask keeps the shadow off the card: the card's centre is outside the mask, a point below it inside.
        let mask = try #require(ambient.mask as? CAShapeLayer)
        let path = try #require(mask.path)
        #expect(!path.contains(CGPoint(x: bar.bounds.midX, y: bar.bounds.midY), using: .evenOdd))
        #expect(path.contains(CGPoint(x: bar.bounds.midX, y: bar.bounds.maxY + 4), using: .evenOdd))
    }

    @Test func unthemedBarUsesSystemColoursAndNoShadow() {
        let bar = Self.bar(colors: nil)
        #expect(bar.cardFillColor == .windowBackgroundColor)
        #expect(bar.cardStrokeColor == .separatorColor)
        #expect(bar.contactShadowLayer.shadowColor?.alpha == 0)
        #expect(bar.ambientShadowLayer.shadowColor?.alpha == 0)
        #expect(bar.matchLabel.textColor == .secondaryLabelColor)
        #expect(TerminalFindLayout.barCornerRadius == 12)
    }

    @Test func colorsSetBeforeTheBarExistsReachIt() throws {
        let driver = try FindTestDriver(harness: GridMouseHarness())
        driver.view.findBarColors = Self.colors
        driver.perform(.showFindInterface)
        #expect(try driver.bar().colors == Self.colors)
    }

    @Test func aThemeChangeRestylesTheShownBar() throws {
        let driver = try FindTestDriver(harness: GridMouseHarness())
        driver.perform(.showFindInterface)
        #expect(try driver.bar().colors == nil)
        driver.view.findBarColors = Self.colors
        let bar = try driver.bar()
        #expect(bar.colors == Self.colors)
        #expect(bar.cardFillColor == TerminalThemeMapping.nsColor(Self.colors.fill))
        #expect(bar.ambientShadowLayer.shadowColor == Self.cg(Self.colors.ambientShadow))
    }
}
