@testable import TerminalKit
import Testing

/// Limits audit (brief T18 B): the glyph cache holds at most `TerminalKitLimits.maxCachedGlyphs` (scalar, face)
/// entries; the lookup that would pass the cap empties it first.
@MainActor
struct TerminalGlyphCacheLimitTests {
    /// First scalar of the distinct scalars looked up (Latin Extended-A onwards: none are surrogates).
    private static let firstScalar: UInt32 = 0x100
    /// First of the scalars that make clusters distinct: CJK ideographs, none canonically equivalent to another
    /// string (the cluster cache is keyed by `String`, which compares canonically).
    private static let firstClusterScalar: UInt32 = 0x4E00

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

    /// The cluster cache (F4): `maxCachedClusters` distinct clusters per face fill it; one more empties it first, so
    /// the count never passes the cap. Each cluster is `e` plus a combining mark plus a distinct ideograph.
    @Test func clusterCacheIsEmptiedWhenAShapeWouldPassTheCap() throws {
        let cache = TerminalGlyphCache(fonts: RenderTestSupport.fonts())
        let limit = TerminalKitLimits.maxCachedClusters
        func cluster(_ index: Int) throws -> String {
            let scalar = try #require(Unicode.Scalar(Self.firstClusterScalar + UInt32(index)))
            return "e\u{301}" + String(scalar)
        }
        for index in 0 ..< limit {
            _ = try cache.line(for: cluster(index), face: .regular)
        }
        #expect(cache.cachedClusterCount(face: .regular) == limit)
        _ = try cache.line(for: cluster(0), face: .regular)
        #expect(cache.cachedClusterCount(face: .regular) == limit)
        _ = try cache.line(for: cluster(limit), face: .regular)
        #expect(cache.cachedClusterCount(face: .regular) == 1)
        #expect(cache.cachedClusterCount(face: .bold) == 0)
    }
}
