import AppKit
import Testing

/// The pixel checks of a demo window capture (TEMB Peer D): the terminal has no theme, so it follows the system
/// appearance (a dark background in dark mode, a light one in light mode), its background reaches its bottom
/// edge (no band of another colour under the last row), and its text shows (the Kite grid is in the capture).
@MainActor
enum DemoCaptureChecks {
    /// Where along the terminal's width its bottom edge is sampled, and how far up from the edge (points): the last
    /// pixel row, and the band SwiftTerm leaves under its last whole row.
    static let edgeFractions = Array(stride(from: 0.05, through: 0.95, by: 0.05))
    static let edgeInsets: [CGFloat] = [1, 4]
    /// How many edge samples may differ from the background (a glyph or the cursor in the last row).
    static let maximumEdgeMisses = 4
    /// Below and above these the background counts as dark and light (mean sRGB channel).
    static let darkLimit = 0.3
    static let lightLimit = 0.7
    /// How densely the terminal is read for its text (every `inkStep`-th pixel), and how many pixels at least.
    static let inkStep = 2
    static let minimumInk = 200

    static func expectTerminalLook(
        of terminal: NSView, in capture: DemoCapture, appearance: NSAppearance.Name, label: String
    ) throws {
        // The background as captured (the terminal's most frequent colour), so the window's colour conversions apply
        // to it as to every pixel it is compared with.
        let place = CapturePixels.place(of: terminal, in: capture.frameView)
        let background = try #require(CapturePixels.dominantColor(
            in: capture.image, rect: place, frameView: capture.frameView, step: inkStep
        ))
        let brightness = CapturePixels.brightness(background)
        if appearance == .darkAqua {
            #expect(brightness < darkLimit, "\(label): the background \(background) is dark")
        } else {
            #expect(brightness > lightLimit, "\(label): the background \(background) is light")
        }
        var misses: [String] = []
        for fraction in edgeFractions {
            for inset in edgeInsets {
                let point = CGPoint(x: place.minX + place.width * fraction, y: place.maxY - inset)
                let pixel = CapturePixels.color(in: capture.image, at: point, frameView: capture.frameView)
                if pixel.map({ CapturePixels.same($0, background) }) != true {
                    misses.append("\(point): \(pixel.map(String.init(describing:)) ?? "none")")
                }
            }
        }
        #expect(
            misses.count <= maximumEdgeMisses,
            "\(label): the terminal's bottom edge is not its background \(background): \(misses)"
        )
        let ink = CapturePixels.inkPixels(
            in: capture.image, rect: place, frameView: capture.frameView, background: background, step: inkStep
        )
        #expect(ink > minimumInk, "\(label): the terminal's text is missing from the capture (\(ink) pixels)")
    }
}
