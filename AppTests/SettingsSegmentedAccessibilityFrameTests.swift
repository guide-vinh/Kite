import AppKit
@testable import Kite
import SwiftUI
import Testing

/// SEGAX (live run 48774083232, basics2r a14 S07): each radio button that assistive apps see in a Settings segmented
/// control covers its segment as drawn. The old stand-in, a native segmented picker with its own layout, put "Bar"
/// over the drawn "Underline", so an accessibility click on Bar chose Underline. The drawn frame is measured from the
/// pixels: the selected item's chip (`ChipFill`), one window per selected option, with titles of unequal widths.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SettingsSegmentedAccessibilityFrameTests {
    private static let size = NSSize(width: 420, height: 60)
    private static let palette = Palette(theme: .kiteSky)
    fileprivate static let titles = ["A", "Bar", "Underline and more"]
    /// How far an accessibility frame's side may sit from the chip's fill (points): the chip's edge stroke and the
    /// pixel grid move the fill's bounds by about a point; the defect was off by tens of points.
    private static let tolerance: CGFloat = 2

    private struct Harness: View {
        @State var selection: Int

        var body: some View {
            SettingsSegmentedControl(
                selection: $selection, options: Array(SettingsSegmentedAccessibilityFrameTests.titles.indices),
                title: { Text(verbatim: SettingsSegmentedAccessibilityFrameTests.titles[$0]) }, label: Text(verbatim: "Harness")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(SettingsSegmentedAccessibilityFrameTests.palette.asset(.cardBackground))
        }
    }

    /// The chip colour as the same hosted capture draws it (as `SettingsSegmentedLightTests`).
    private func chipColor() async throws -> RGBA {
        let stack = ZStack {
            Self.palette.asset(.cardBackground)
            Self.palette.asset(.chipFill)
        }
        let window = HostingWindowFactory.makeWindow(with: stack, size: Self.size, appearance: .aqua)
        defer { window.close() }
        let point = CGPoint(x: Self.size.width / 2, y: Self.size.height / 2)
        _ = await Poll.until { PixelProbe.color(in: window, at: point) != nil }
        return try #require(PixelProbe.color(in: window, at: point))
    }

    /// The horizontal extent (points from the content view's leading edge) of the pixels drawn in `color`.
    private func span(of color: RGBA, in window: NSWindow) -> ClosedRange<CGFloat>? {
        let pixels = PixelProbe.pixels(in: window)
        let scale = (CGFloat(pixels.count) / (Self.size.width * Self.size.height)).squareRoot()
        let width = Int((Self.size.width * scale).rounded())
        let columns = pixels.indices.filter { PixelProbe.matches(pixels[$0], color) }.map { $0 % width }
        guard let first = columns.min(), let last = columns.max() else { return nil }
        return CGFloat(first) / scale ... CGFloat(last + 1) / scale
    }

    @Test(arguments: [0, 1, 2])
    func eachRadioButtonCoversItsDrawnSegment(selected: Int) async throws {
        let chip = try await chipColor()
        let window = HostingWindowFactory.makeWindow(
            with: Harness(selection: selected).environment(\.palette, Self.palette), size: Self.size, appearance: .aqua
        )
        defer { window.close() }
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let drawn = try #require(span(of: chip, in: window), "the selected item's chip is drawn")
        let radios = AccessibilityNodeWalker.nodes(in: window)
            .filter { $0.role == NSAccessibility.Role.radioButton.rawValue }
        let title = Self.titles[selected]
        let radio = try #require(radios.first { $0.label == title }, "radio buttons: \(radios.map(\.label))")
        let frame = window.convertFromScreen(radio.screenFrame)
        #expect(frame.height > 0, "\(title): \(frame)")
        #expect(abs(frame.minX - drawn.lowerBound) <= Self.tolerance, "\(title): AX \(frame), drawn \(drawn)")
        #expect(abs(frame.maxX - drawn.upperBound) <= Self.tolerance, "\(title): AX \(frame), drawn \(drawn)")
    }
}
