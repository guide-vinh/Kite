import CoreText
import Foundation

/// Finds and caches what the renderer draws per cell (TE-REN-01/02): the glyph of a single scalar in a face — or,
/// when the face lacks it, in the face's cascade and then CoreText's fallback, never a colour emoji font for a
/// one-cell scalar when a text font has it (`TerminalGlyphFallback`) — keyed by (scalar, face); and a shaped
/// `CTLine` per multi-scalar cluster and face (ligatures off, colour from the context). Each cache is emptied when
/// it reaches its `TerminalKitLimits` cap.
final class TerminalGlyphCache {
    let fonts: TerminalFontSet
    private var glyphs: [UInt64: TerminalGlyph?] = [:]
    private var clusters: [[String: CTLine]] = Array(repeating: [:], count: TerminalFontFace.allCases.count)
    /// Bits of the cache key that hold the face, below the scalar value.
    private static let faceKeyBits: UInt64 = 8

    init(fonts: TerminalFontSet) {
        self.fonts = fonts
    }

    /// How many (scalar, face) lookups are cached (read by tests).
    var cachedGlyphCount: Int {
        glyphs.count
    }

    /// How many shaped clusters are cached for `face` (read by tests, brief T18 F4).
    func cachedClusterCount(face: TerminalFontFace) -> Int {
        clusters[face.rawValue].count
    }

    /// The glyph for `scalar` in `face`, nil when no font draws it.
    func glyph(for scalar: Unicode.Scalar, face: TerminalFontFace) -> TerminalGlyph? {
        let key = UInt64(scalar.value) << Self.faceKeyBits | UInt64(face.rawValue)
        if let cached = glyphs[key] {
            return cached
        }
        if glyphs.count >= TerminalKitLimits.maxCachedGlyphs {
            glyphs.removeAll(keepingCapacity: true)
        }
        let found = TerminalGlyphFallback.glyph(for: scalar, in: fonts.font(for: face))
        // `.some` so a scalar no font draws is cached as "none" instead of removing the key.
        glyphs[key] = .some(found)
        return found
    }

    /// The shaped line for a cluster's `text` in `face`.
    func line(for text: String, face: TerminalFontFace) -> CTLine {
        if let cached = clusters[face.rawValue][text] {
            return cached
        }
        if clusters[face.rawValue].count >= TerminalKitLimits.maxCachedClusters {
            clusters[face.rawValue].removeAll(keepingCapacity: true)
        }
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): fonts.font(for: face),
            NSAttributedString.Key(kCTLigatureAttributeName as String): TerminalRenderLayout.ligaturesOff,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        clusters[face.rawValue][text] = line
        return line
    }
}
