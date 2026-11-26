import CoreGraphics
import Foundation
import LiveCheckCore

/// One terminal pill's leading mark for L2.ai.codexPill: the pill's AX texts, identifier and frame, its mark box
/// (`L2PillMarkGeometry`) in points and in the window crop's pixels, the box cut from the crop and saved as its own
/// evidence PNG, and the glyph read from it (`L2PillGlyph`; `nil` when the box could not be cut).
@MainActor
struct L2PillMarkCrop {
    let name: String
    let texts: [String]
    let identifier: String?
    let frame: CGRect?
    let pixelBox: CGRect?
    let file: String
    let glyph: L2PillGlyph?

    /// Cuts `pill`'s mark box out of `image`, the screenshot of the window at `window` (global points).
    static func cut(
        _ pill: AXElement, _ name: String, image: RGBAImage?, window: CGRect?, _ context: CheckContext
    ) -> L2PillMarkCrop {
        let frame = TerminalAX.frame(of: pill)
        let pixelBox: CGRect? = if let frame, let window, let image {
            L2PillMarkGeometry.pixelBox(
                L2PillMarkGeometry.markBox(pill: frame), window: window, imageWidth: image.width
            )
        } else {
            nil
        }
        let crop = pixelBox.flatMap { box in
            image?.cropped(x: Int(box.minX), y: Int(box.minY), width: Int(box.width), height: Int(box.height))
        }
        return L2PillMarkCrop(
            name: name, texts: TerminalAX.ownTexts(pill).compactMap(\.self), identifier: pill.identifier,
            frame: frame, pixelBox: pixelBox, file: save(crop, context), glyph: crop.map(L2PillGlyph.init(image:))
        )
    }

    /// The readout lines of this mark.
    var lines: [String] {
        [
            "\(name) pill texts: " + (texts.isEmpty ? "none" : texts.joined(separator: " | ")),
            "\(name) pill identifier: " + (identifier ?? "none"),
            "\(name) pill frame: " + (frame.map(TerminalGeometry.describe) ?? "no frame")
                + ", mark box in pixels: " + (pixelBox.map(TerminalGeometry.describe) ?? "none"),
            "\(name) mark crop: \(file), ink pixels: " + (glyph.map { "\($0.inkCount)" } ?? "not cut"),
        ]
    }

    /// Writes the mark's crop as the check's next PNG; returns its name, or why there is none.
    private static func save(_ crop: RGBAImage?, _ context: CheckContext) -> String {
        guard let crop else { return "none (box not inside the window crop)" }
        let url = context.evidence.nextScreenshotURL(checkID: context.currentCheckID)
        do {
            try PNGCodec.write(crop, to: url)
            return url.lastPathComponent
        } catch {
            return "not written: \(error.localizedDescription)"
        }
    }
}
