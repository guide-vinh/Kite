import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Every asset color name in `ColorAssetName` exists in the app's asset catalog with a light and a dark value.
@MainActor
struct PaletteTests {
    @Test(arguments: ColorAssetName.allCases)
    func assetColorResolvesInLightAndDark(name: ColorAssetName) throws {
        #expect(NSColor(named: name.rawValue) != nil, "missing color asset \(name.rawValue)")
        #expect(try resolvedComponents(of: KiteTheme.nsColor(name), appearance: .aqua).count == 4)
        #expect(try resolvedComponents(of: KiteTheme.nsColor(name), appearance: .darkAqua).count == 4)
    }

    @Test func terminalANSIListsTheSixteenSlotsInOrder() {
        #expect(ColorAssetName.terminalANSI.count == 16)
        let expected = (0 ..< 16).map { String(format: "TerminalANSI%02d", $0) }
        #expect(ColorAssetName.terminalANSI.map(\.rawValue) == expected)
    }

    @Test func kiteLightAndDarkTerminalBackgroundsDiffer() {
        let light = KiteTheme.terminalTheme(for: .light)
        let dark = KiteTheme.terminalTheme(for: .dark)
        #expect(light.background != dark.background)
        #expect(light != dark)
    }

    @Test func everyAssetColorIsListed() {
        // 23 round-1 + RunningIndicator, SecondaryLabel (Fix round 2)
        // + AccentColor, TreeIndentGuide, PrimaryButtonFill (Fix round 3)
        // + 20 terminal theme colours (fg, bg, cursor, selection, 16 ANSI; Fix round resumed).
        #expect(ColorAssetName.allCases.count == 48)
        #expect(Set(ColorAssetName.allCases.map(\.rawValue)).count == ColorAssetName.allCases.count)
    }

    @Test(arguments: [
        ColorAssetName.statusModifiedText,
        .errorBannerBackground,
        .gitOperationText,
        .terminalBackground,
        .terminalForeground
    ])
    func assetColorHasDistinctDarkValue(name: ColorAssetName) throws {
        let color = try #require(NSColor(named: name.rawValue))
        let light = try resolvedComponents(of: color, appearance: .aqua)
        let dark = try resolvedComponents(of: color, appearance: .darkAqua)
        #expect(light != dark)
    }

    @Test func conflictedBadgeLetterIsWhiteInBothAppearances() throws {
        let color = try #require(NSColor(named: ColorAssetName.statusConflictedText.rawValue))
        #expect(try resolvedComponents(of: color, appearance: .aqua) == [1, 1, 1, 1])
        #expect(try resolvedComponents(of: color, appearance: .darkAqua) == [1, 1, 1, 1])
    }

    private func resolvedComponents(of color: NSColor, appearance name: NSAppearance.Name) throws -> [Double] {
        let appearance = try #require(NSAppearance(named: name))
        var components: [Double] = []
        appearance.performAsCurrentDrawingAppearance {
            if let srgb = color.usingColorSpace(.sRGB) {
                let precision = 1000.0
                components = [srgb.redComponent, srgb.greenComponent, srgb.blueComponent, srgb.alphaComponent]
                    .map { ($0 * precision).rounded() / precision }
            }
        }
        #expect(components.count == 4)
        return components
    }
}
