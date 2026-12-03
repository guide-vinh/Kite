import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Round 3 item 2: the Settings segmented control in light mode, rendered. On the `CardBackground` group box its track
/// is `TabStripBackground` with a 1 pt `Separator` edge, and the selected item is the editor tab's raised chip
/// (`ChipFill` with its `ChipHighlight` edge; the shadow is not captured by `cacheDisplay`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SettingsSegmentedLightTests {
    private static let size = NSSize(width: 360, height: 60)
    private static let palette = Palette(theme: .kiteSky)
    /// Pixels a 2× render must show of a colour for it to count as drawn (a few rows of the 26 pt track).
    private static let minimumArea = 200
    /// The 1 pt edge: two pixel rows along the track's straight top and bottom at 2×.
    private static let minimumEdgeArea = 50

    private struct Harness: View {
        @State var selection = 1

        var body: some View {
            SettingsSegmentedControl(
                selection: $selection, options: [0, 1, 2],
                title: { Text(verbatim: "Option \($0)") }, label: Text(verbatim: "Harness")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SettingsSegmentedLightTests.palette.asset(.cardBackground))
        }
    }

    /// `layers` stacked (bottom first) as the same hosted capture draws them: colour management moves a SwiftUI fill
    /// slightly off its asset value, so pixels are compared with references drawn the same way (as `TabChipTests`).
    private func reference(_ layers: [ColorAssetName]) async throws -> RGBA {
        let stack = ZStack {
            ForEach(Array(layers.enumerated()), id: \.offset) { Self.palette.asset($0.element) }
        }
        let window = HostingWindowFactory.makeWindow(with: stack, size: Self.size, appearance: .aqua)
        defer { window.close() }
        let point = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2)
        _ = await Poll.until { PixelProbe.color(in: window, at: point) != nil }
        return try #require(PixelProbe.color(in: window, at: point))
    }

    private func count(_ color: RGBA, in pixels: [RGBA]) -> Int {
        pixels.filter { PixelProbe.matches($0, color) }.count
    }

    @Test func trackEdgeAndChipUseTheirTokens() async throws {
        let window = HostingWindowFactory.makeWindow(
            with: Harness().environment(\.palette, Self.palette), size: Self.size, appearance: .aqua
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let pixels = PixelProbe.pixels(in: window)
        let track = try await reference([.cardBackground, SettingsControlStyle.segmentedTrack])
        let edge = try await reference([
            .cardBackground, SettingsControlStyle.segmentedTrack, SettingsControlStyle.segmentedTrackEdge,
        ])
        let chip = try await reference([.cardBackground, .chipFill])
        #expect(!PixelProbe.matches(track, chip), "the chip stands out from the track")
        #expect(count(track, in: pixels) >= Self.minimumArea, "TabStripBackground track over the group box")
        #expect(count(chip, in: pixels) >= Self.minimumArea, "ChipFill selected item")
        #expect(count(edge, in: pixels) >= Self.minimumEdgeArea, "1 pt Separator edge on the track")
    }
}
