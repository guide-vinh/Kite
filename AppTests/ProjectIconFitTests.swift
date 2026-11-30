import CoreGraphics
@testable import Kite
import Testing

/// An opaque app icon fills its avatar; an icon with transparency is inset on the plate (VIRAIL).
struct ProjectIconFitTests {
    private static let side = 96

    private func image(_ paint: (CGContext, CGFloat) -> Void) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: Self.side, height: Self.side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
        paint(context, CGFloat(Self.side))
        return try #require(context.makeImage())
    }

    @Test func anOpaqueSquareFills() throws {
        let square = try image { context, side in context.fill(CGRect(x: 0, y: 0, width: side, height: side)) }
        #expect(ProjectIconFit.of(square) == .fill)
    }

    /// An `.appiconset` or Android launcher icon trimmed to its rounded square: its corners are transparent.
    @Test func aRoundedAppIconFills() throws {
        let rounded = try image { context, side in
            let radius = side * 0.225
            context.addPath(CGPath(
                roundedRect: CGRect(x: 0, y: 0, width: side, height: side), cornerWidth: radius, cornerHeight: radius,
                transform: nil
            ))
            context.fillPath()
        }
        #expect(ProjectIconFit.of(rounded) == .fill)
    }

    @Test func aRoundMarkIsInset() throws {
        let disc = try image { context, side in context.fillEllipse(in: CGRect(x: 0, y: 0, width: side, height: side)) }
        #expect(ProjectIconFit.of(disc) == .inset)
    }

    /// A logo trimmed to its edges: bars on transparency.
    @Test func aTrimmedLogoIsInset() throws {
        let bars = try image { context, side in
            for (index, height) in [0.6, 1, 0.45].enumerated() {
                context.fill(CGRect(x: side * 0.36 * CGFloat(index), y: 0, width: side * 0.28, height: side * height))
            }
        }
        #expect(ProjectIconFit.of(bars) == .inset)
    }

    @Test func theThresholdsDecide() throws {
        let half = try image { context, side in context.fill(CGRect(x: 0, y: 0, width: side, height: side / 2)) }
        #expect(ProjectIconFit.coverage(of: half, alphaThreshold: 128) == 0.5)
        #expect(ProjectIconFit.of(half, minCoverage: 0.5) == .fill)
        #expect(ProjectIconFit.of(half) == .inset)
        let faint = try image { context, side in
            context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.3))
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        }
        #expect(ProjectIconFit.of(faint) == .inset, "a faint wash is not opaque")
    }
}
