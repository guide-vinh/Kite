import CoreGraphics
import TerminalCore
@testable import TerminalKit
import Testing

/// The renderer's `CGColor` cache (brief T17 round B2): the same colours as `TerminalRGB.cgColor`, one object per
/// (colour, alpha), bounded by `TerminalKitLimits.maxCachedColors`.
struct TerminalColorCacheTests {
    @Test func returnsTheSameColourAsCreatingIt() {
        let cache = TerminalColorCache()
        let rgb = TerminalRGB(red: 12, green: 200, blue: 77)
        #expect(cache.color(rgb) == rgb.cgColor)
        #expect(cache.color(rgb, alpha: 0.25) == rgb.cgColor(alpha: 0.25))
    }

    @Test func cachesOneObjectPerColourAndAlpha() {
        let cache = TerminalColorCache()
        let rgb = TerminalRGB(red: 1, green: 2, blue: 3)
        #expect(cache.color(rgb) === cache.color(rgb))
        #expect(cache.color(rgb, alpha: 0.5) !== cache.color(rgb))
        #expect(cache.color(TerminalRGB(red: 1, green: 2, blue: 4)) !== cache.color(rgb))
        #expect(cache.count == 3)
    }

    @Test func isEmptiedWhenItReachesItsLimit() {
        let cache = TerminalColorCache()
        let limit = TerminalKitLimits.maxCachedColors
        for index in 0 ..< limit {
            _ = cache.color(TerminalRGB(red: UInt8(index & 0xFF), green: UInt8(index >> 8), blue: 0))
        }
        #expect(cache.count == limit)
        let extra = TerminalRGB(red: 0, green: 0, blue: 255)
        #expect(cache.color(extra) == extra.cgColor)
        #expect(cache.count == 1)
    }
}
