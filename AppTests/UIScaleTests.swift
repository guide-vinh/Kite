import CoreGraphics
@testable import Kite
import SwiftUI
import Testing

/// The UI text size scale (step 28, ADR 0036): the four factors, Medium identity, the 0.5 pt / 1 pt rounding with
/// ties up, the 10 pt text floor, and the ramp table of brief 28 cell by cell.
struct UIScaleTests {
    private static let sizes = UITextSize.allCases
    private static let small = UITextSize.small.scale
    private static let large = UITextSize.large.scale
    private static let extraLarge = UITextSize.extraLarge.scale

    @Test func theFourFactors() {
        #expect(Self.sizes == [.small, .medium, .large, .extraLarge])
        #expect(Self.sizes.map(\.scale.factor) == [0.9, 1, 1.15, 1.3])
        #expect(UITextSize.medium.scale == UIScale.medium)
        #expect(AppSettings.uiTextSize.defaultValue == .medium)
        #expect(EnvironmentValues().uiScale == .medium)
    }

    /// Medium returns every base unchanged, fractional ones included (no rounding at all).
    @Test(arguments: [6.5, 9, 10.5, 11, 11.5, 12.5, 13, 13.3, 17, 22, 30] as [CGFloat])
    func mediumIsTheIdentity(_ base: CGFloat) {
        #expect(UIScale.medium.textSize(base) == base)
        #expect(UIScale.medium.length(ScalableLength(base)) == base)
    }

    @Test func textRoundsToHalfPointsWithTiesUp() {
        #expect(Self.small.textSize(12.5) == 12, "11.25 is a tie: up to 11.5, then the tier rule (brief 30)")
        #expect(Self.extraLarge.textSize(12.5) == 16.5, "16.25 is a tie: up")
        #expect(Self.large.textSize(15) == 17.5, "17.25 is a tie: up")
        #expect(Self.large.textSize(13) == 15, "14.95 rounds to 15")
        #expect(Self.large.textSize(14) == 16, "16.1 rounds to 16")
    }

    @Test func lengthsRoundToWholePointsWithTiesUp() {
        #expect(Self.small.length(5) == 5, "4.5 is a tie: up")
        #expect(Self.extraLarge.length(5) == 7, "6.5 is a tie: up")
        #expect(Self.small.length(45) == 41, "40.5 is a tie: up")
        #expect(Self.small.length(24) == 22)
        #expect(Self.large.length(26) == 30)
    }

    /// Small text never goes under 10 pt, and the floor never enlarges a base that is already smaller.
    @Test func textHasATenPointFloor() {
        #expect(Self.small.textSize(10.5) == 10, "9.45 → 9.5 → floor 10")
        #expect(Self.small.textSize(11) == 10.5, "9.9 → 10, then one step above the caption tier (brief 30)")
        #expect(Self.small.textSize(10) == 10, "9 → floor 10")
        #expect(Self.small.textSize(9) == 9, "a 9 pt base is not enlarged to 10")
        #expect(Self.small.textSize(8) == 8)
    }

    /// Every type ramp step grows (or stays) from Small to Extra Large.
    @Test(arguments: Self.rampSteps)
    func rampStepsGrowWithTheSize(_ base: CGFloat) {
        let resolved = Self.sizes.map { $0.scale.textSize(base) }
        for (smaller, larger) in zip(resolved, resolved.dropFirst()) {
            #expect(smaller <= larger, "\(base): \(resolved)")
        }
    }

    /// The type ramp table of brief 28 (Small, Medium, Large, Extra Large), with Small's tier rule (brief 30 A).
    @Test func rampTable() {
        let table: [(CGFloat, [CGFloat])] = [
            (TypeRamp.caption, [10, 10.5, 12, 13.5]),
            (TypeRamp.secondary, [10.5, 11, 12.5, 14.5]),
            (TypeRamp.hint, [11, 11.5, 13, 15]),
            (TypeRamp.small, [11.5, 12, 14, 15.5]),
            (TypeRamp.tab, [12, 12.5, 14.5, 16.5]),
            (TypeRamp.body, [12.5, 13, 15, 17]),
            (TypeRamp.compactTitle, [13, 14, 16, 18]),
            (TypeRamp.paneTitle, [13.5, 15, 17.5, 19.5]),
            (TypeRamp.field, [15.5, 17, 19.5, 22]),
            (Typography.detailTitleSize, [20, 22, 25.5, 28.5]),
            (TypeRamp.display, [27, 30, 34.5, 39]),
        ]
        for (base, expected) in table {
            #expect(Self.sizes.map { $0.scale.textSize(base) } == expected, "\(base)")
        }
    }

    /// The length table of brief 28. 50 × 1.15 is 57.4999… in binary floating point, so it rounds to 57.
    @Test func lengthTable() {
        let table: [(ScalableLength, [CGFloat])] = [
            (Layout.treeRowHeight, [22, 24, 28, 31]),
            (Layout.changeRowHeight, [22, 24, 28, 31]),
            (Layout.editorTabChipHeight, [25, 28, 32, 36]),
            (Layout.navigatorChipHeight, [23, 26, 30, 34]),
            (Layout.quickOpenRowHeight, [32, 36, 41, 47]),
            (Layout.quickOpenFieldHeight, [45, 50, 57, 65]),
            (Layout.quickOpenWidth, [576, 640, 736, 832]),
            (Layout.projectRailWidth, [47, 52, 60, 68]),
            (Layout.projectRailExpandedWidth, [191, 212, 244, 276]),
            (Layout.spacingMedium, [7, 8, 9, 10]),
            (Layout.spacingXSmall, [4, 4, 5, 5]),
            (Layout.editorTabIconSize, [13, 14, 16, 18]),
        ]
        for (length, expected) in table {
            #expect(Self.sizes.map { $0.scale.length(length) } == expected, "\(length.base)")
        }
    }

    /// A glyph token scales as a length (whole points, no text floor); a text token by the text rule.
    @Test func glyphsScaleAsLengthsAndTextAsText() {
        #expect(Self.small.font(.glyph(Layout.editorTabIconSize)) == Font.system(size: 13))
        #expect(Self.small.font(.glyph(9)) == Font.system(size: 8))
        #expect(Self.small.font(FontToken(size: 9)) == Font.system(size: 9))
        #expect(Self.large.font(FontToken(size: 12.5, weight: .medium)) == Font.system(size: 14.5, weight: .medium))
    }

    /// Text-style tokens: the style's own font at Medium; at other sizes a system font of its scaled macOS size, with
    /// the weight (`.bold()` as bold) and italic kept.
    @Test func textStyleTokensAtOtherSizes() {
        #expect(Self.large.font(.style(.body)) == Font.system(size: 15))
        #expect(Self.large.font(.style(.callout, weight: .medium)) == Font.system(size: 14, weight: .medium))
        #expect(Self.extraLarge.font(.style(.caption, bold: true)) == Font.system(size: 13, weight: .bold))
        #expect(Self.large.font(FontToken(size: 12.5, italic: true)) == Font.system(size: 14.5).italic())
        #expect(Self.large.font(Typography.mono) == Font.system(size: 14, design: .monospaced))
    }

    @Test func insetsScaleEachEdge() {
        let insets = Self.extraLarge.insets(top: 8, leading: 12, bottom: 0, trailing: 16)
        #expect(insets == EdgeInsets(top: 10, leading: 16, bottom: 0, trailing: 21))
        #expect(UIScale.medium.insets(top: 8, leading: 12) == EdgeInsets(top: 8, leading: 12, bottom: 0, trailing: 0))
    }

    private static let rampSteps: [CGFloat] = [
        TypeRamp.caption, TypeRamp.secondary, TypeRamp.hint, TypeRamp.small, TypeRamp.tab, TypeRamp.body,
        TypeRamp.compactTitle, TypeRamp.paneTitle, TypeRamp.field, Typography.detailTitleSize, TypeRamp.display,
    ]
}
