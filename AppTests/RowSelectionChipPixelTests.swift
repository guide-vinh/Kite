import AppKit
@testable import Kite
import SwiftUI
import Testing

/// UX2-22: the unfocused selected row is an opaque chip, `PressedFill` over `ChipFill` (High Contrast, UX2-52:
/// `SelectionUnfocused`), in every theme and mode. The translucent chip alone let the native unemphasized selection
/// under the row show through (a near-black slab in dark mode), so the chip's centre must be the same colour over a
/// black and over a white backdrop.
@MainActor
struct RowSelectionChipPixelTests {
    private static let size = NSSize(width: 200, height: 40)
    private static let centre = CGPoint(x: size.width / 2, y: size.height / 2)
    private static let appearances: [NSAppearance.Name] = [.aqua, .darkAqua]

    private func centreColour(of view: some View, appearance: NSAppearance.Name) async throws -> RGBA {
        let window = HostingWindowFactory.makeWindow(with: view, size: Self.size, appearance: appearance)
        defer { window.close() }
        _ = await Poll.until { PixelProbe.color(in: window, at: Self.centre) != nil }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return try #require(PixelProbe.color(in: window, at: Self.centre))
    }

    private func chip(_ palette: Palette, over backdrop: Color) -> some View {
        SelectionBackgroundView(style: .unfocused)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(backdrop)
            .environment(\.palette, palette)
    }

    /// The intended chip: `PressedFill` on `ChipFill` (High Contrast: `SelectionUnfocused`), drawn the same way
    /// (colour management moves fills slightly off their asset value).
    private func reference(_ palette: Palette) -> some View {
        let isHighContrast = palette.theme == .highContrast
        let layers: [ColorAssetName] = isHighContrast ? [.selectionUnfocused] : [.chipFill, .pressedFill]
        return ZStack {
            ForEach(Array(layers.enumerated()), id: \.offset) { palette.asset($0.element) }
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: ThemeID.allCases)
    func unfocusedChipIsOpaqueAndTheIntendedColour(theme: ThemeID) async throws {
        let palette = Palette(theme: theme)
        for appearance in Self.appearances {
            let expected = try await centreColour(of: reference(palette), appearance: appearance)
            let overBlack = try await centreColour(of: chip(palette, over: .black), appearance: appearance)
            let overWhite = try await centreColour(of: chip(palette, over: .white), appearance: appearance)
            let label = "\(theme) \(appearance.rawValue)"
            #expect(PixelProbe.matches(overBlack, overWhite), "\(label) opaque: \(overBlack) over black, \(overWhite)")
            #expect(near(overBlack, expected), "\(label): \(overBlack), expected \(expected)")
        }
    }

    /// The chip is drawn in the shadow's compositing group, which blends the two fills a few 8-bit steps apart from
    /// two stacked full-window colours (seen: 3/255 darker in light mode); far below the near-black slab's distance.
    private static let referenceTolerance = 5.0 / 255.0

    private func near(_ actual: RGBA, _ expected: RGBA) -> Bool {
        abs(actual.red - expected.red) <= Self.referenceTolerance
            && abs(actual.green - expected.green) <= Self.referenceTolerance
            && abs(actual.blue - expected.blue) <= Self.referenceTolerance
    }

    @Test func onlyTheUnfocusedChipHasABase() {
        #expect(RowSelectionStyle.unfocused.base(theme: .kiteSky) == .chipFill)
        #expect(RowSelectionStyle.focused.base(theme: .kiteSky) == nil)
        #expect(RowSelectionStyle.none.base(theme: .kiteSky) == nil)
    }
}
