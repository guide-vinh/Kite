import AppKit
@testable import Kite
import SwiftUI
import Testing

/// A key cap's text is one point below the resolved hint at every UI text size (brief 30 D), floored by the normal
/// rule, and a one-glyph cap stays square.
@MainActor
struct KeyCapTextSizeTests {
    @Test(arguments: zip(UITextSize.allCases, [10, 10.5, 12, 14] as [CGFloat]))
    func capTextIsOneBelowTheHint(size: UITextSize, expected: CGFloat) {
        let scale = size.scale
        #expect(scale.resolvedSize(Typography.keyCapGlyph) == expected, "\(size)")
        #expect(expected == scale.textSize(Typography.keyCapHintSize) - Typography.keyCapHintOffset, "\(size)")
    }

    @Test func mediumIsUnchanged() {
        #expect(UIScale.medium.resolvedSize(Typography.keyCapGlyph) == 10.5)
        #expect(UIScale.medium.font(Typography.keyCapGlyph) == Font.system(size: 10.5, weight: .medium))
    }

    /// A one-glyph cap keeps Medium's near-square shape at every size (`KeyCapLayout`: never narrower than tall, and
    /// the Extra Large text does not make it taller than wide).
    @Test(arguments: UITextSize.allCases)
    func oneGlyphCapKeepsItsShape(size: UITextSize) {
        let fitting = capSize(at: size)
        let medium = capSize(at: .medium)
        #expect(fitting.width >= fitting.height, "\(size): \(fitting)")
        #expect(
            fitting.width / fitting.height <= medium.width / medium.height + Self.shapeTolerance,
            "\(size): \(fitting)"
        )
    }

    private func capSize(at size: UITextSize) -> NSSize {
        let view = KeyCapView(text: "⌘").environment(\.uiScale, size.scale).environment(
            \.palette,
            Palette(theme: .kiteSky)
        )
        return NSHostingView(rootView: view).fittingSize
    }

    /// How much a cap's width/height ratio may exceed Medium's (whole-point rounding of the parts).
    private static let shapeTolerance: CGFloat = 0.1
}
