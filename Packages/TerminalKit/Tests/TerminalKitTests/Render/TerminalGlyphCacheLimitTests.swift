@testable import TerminalKit
import Testing

/// Limits audit (brief T18 B): the glyph cache holds at most `TerminalKitLimits.maxCachedGlyphs` (scalar, face)
/// entries; the lookup that would pass the cap empties it first.
@MainActor
struct TerminalGlyphCacheLimitTests {
    /// First scalar of the distinct scalars looked up (Latin Extended-A onwards: none are surrogates).
    private static let firstScalar: UInt32 = 0x100

    @Test func cacheIsEmptiedWhenALookupWouldPassTheCap() throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        let limit = TerminalKitLimits.maxCachedGlyphs
        for offset in 0 ..< UInt32(limit) {
            let scalar = try #require(Unicode.Scalar(Self.firstScalar + offset))
            _ = cache.glyph(for: scalar, face: .regular)
        }
        #expect(cache.cachedGlyphCount == limit)
        let again = try #require(Unicode.Scalar(Self.firstScalar))
        _ = cache.glyph(for: again, face: .regular)
        #expect(cache.cachedGlyphCount == limit)
        let extra = try #require(Unicode.Scalar(Self.firstScalar + UInt32(limit)))
        _ = cache.glyph(for: extra, face: .regular)
        #expect(cache.cachedGlyphCount == 1)
    }
}
