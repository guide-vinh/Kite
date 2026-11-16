import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// The T8 snapshots (TE-REN-03/04/11/12): every sample in Kite Sky light and dark, at 1× and 2×, rendered offscreen
/// and checked for basic facts in every run. With `KITE_SNAPSHOT_DIR=<dir>` the PNGs are also written there as
/// `t8-<sample>-<light|dark>@<1|2>x.png` for a person to look at; nothing is compared against stored images.
@MainActor
@Suite(.mainActorHeavy)
struct TerminalRenderSnapshotTests {
    static let directoryVariable = "KITE_SNAPSHOT_DIR"
    /// At least this fraction of the pixels differ from the background (the sample really drew something).
    static let minimumInkFraction = 0.01

    static var snapshotDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment[directoryVariable], !path.isEmpty else {
            return nil
        }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    @Test(arguments: RenderSnapshotSample.allCases, KiteSkyTheme.Variant.allCases)
    func snapshot(sample: RenderSnapshotSample, variant: KiteSkyTheme.Variant) throws {
        for scale in RenderTestSupport.scales {
            let renderer = try RenderTestSupport.renderer(scale: scale, variant: variant)
            let canvas = try sample.render(with: renderer)
            let label = "\(sample.rawValue) \(variant) @\(Int(scale))x"
            let background = renderer.colors.palette.background
            let colors = canvas.colors()
            let ink = canvas.inkPixels(
                in: CGRect(
                    x: 0,
                    y: 0,
                    width: CGFloat(canvas.pixelWidth) / scale,
                    height: CGFloat(canvas.pixelHeight) / scale
                ),
                background: background
            ).count
            #expect(Double(ink) >= Self.minimumInkFraction * Double(canvas.pixelWidth * canvas.pixelHeight), "\(label)")
            #expect(colors.contains(background), "\(label): the theme background")
            for expected in sample.expectedColors(renderer) {
                let found = colors
                    .contains { TerminalUnderlineStyleTests.distance($0, expected.color) <= expected.tolerance }
                #expect(found, "\(label): no pixel near \(expected.color)")
            }
            if let directory = Self.snapshotDirectory {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let name = "t8-\(sample.rawValue)-\(variant.rawValue)@\(Int(scale))x.png"
                try canvas.pngData().write(to: directory.appending(path: name))
            }
        }
    }
}
