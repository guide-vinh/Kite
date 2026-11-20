import CoreGraphics
import IOSurface
@testable import TerminalKit
import Testing

/// The layer's IOSurface-backed stores (brief T17 round B5): made in the requested format, tagged with its colour
/// space, and a shifted copy between two of them moves whole pixel rows.
@MainActor
struct TerminalBackingSurfaceTests {
    static let width = 4
    static let height = 6

    static func format(surface: Bool) throws -> TerminalBackingFormat {
        try TerminalBackingFormat(
            pixelWidth: width, pixelHeight: height, scale: 1,
            colorSpace: #require(CGColorSpace(name: CGColorSpace.displayP3)),
            bitmapInfo: TerminalRenderLayout.backingBitmapInfo, isLayerSurface: surface
        )
    }

    /// Fills pixel row `y` of `store` with the gray level `y + 1` (one byte per channel).
    static func paintRows(_ store: TerminalBackingStore) throws {
        let data = try #require(store.context.data).assumingMemoryBound(to: UInt8.self)
        for y in 0 ..< height {
            for x in 0 ..< width * TerminalBackingStore.bytesPerPixel {
                data[y * store.context.bytesPerRow + x] = UInt8(y + 1)
            }
        }
    }

    static func rowLevel(_ store: TerminalBackingStore, _ y: Int) throws -> UInt8 {
        try #require(store.context.data).assumingMemoryBound(to: UInt8.self)[y * store.context.bytesPerRow]
    }

    @Test func aLayerStoreIsAnIOSurfaceTaggedWithItsColourSpace() throws {
        let store = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        let surface = try #require(store.surface)
        #expect(IOSurfaceGetWidth(surface) == Self.width)
        #expect(IOSurfaceGetHeight(surface) == Self.height)
        #expect(IOSurfaceGetPixelFormat(surface) == TerminalBackingSurface.pixelFormat)
        #expect(store.context.bytesPerRow == IOSurfaceGetBytesPerRow(surface))
        let tag = IOSurfaceCopyValue(surface, kIOSurfaceColorSpace)
        #expect(tag.flatMap { CGColorSpace(propertyListPlist: $0) }?.name == CGColorSpace.displayP3)
        #expect(!store.isInUse, "nothing shows it")
        #expect(try TerminalBackingStore(format: Self.format(surface: false))?.surface == nil)
    }

    @Test(arguments: [0, 1, 4])
    func aShiftedCopyMovesWholeRowsUp(pixels: Int) throws {
        let source = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        let target = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        source.lock()
        try Self.paintRows(source)
        source.unlock()
        source.lock(readOnly: true)
        target.lock()
        target.copy(from: source, shiftedUpByPixels: pixels)
        target.unlock()
        source.unlock(readOnly: true)
        for y in 0 ..< Self.height - pixels {
            #expect(try Self.rowLevel(target, y) == UInt8(y + pixels + 1), "row \(y), shift \(pixels)")
        }
    }

    /// A negative shift moves the rows down (brief KX-07): source row `y` lands on row `y + pixels`.
    @Test(arguments: [1, 4])
    func aShiftedCopyMovesWholeRowsDown(pixels: Int) throws {
        let source = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        let target = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        source.lock()
        try Self.paintRows(source)
        source.unlock()
        source.lock(readOnly: true)
        target.lock()
        target.copy(from: source, shiftedUpByPixels: -pixels)
        target.unlock()
        source.unlock(readOnly: true)
        for y in pixels ..< Self.height {
            #expect(try Self.rowLevel(target, y) == UInt8(y - pixels + 1), "row \(y), shift down \(pixels)")
        }
    }

    @Test(arguments: [2, -2])
    func anInPlaceShiftMovesWholeRows(pixels: Int) throws {
        let store = try #require(TerminalBackingStore(format: Self.format(surface: false)))
        try Self.paintRows(store)
        store.shiftUp(byPixels: pixels)
        let kept = pixels > 0 ? 0 ..< Self.height - pixels : -pixels ..< Self.height
        for y in kept {
            #expect(try Self.rowLevel(store, y) == UInt8(y + pixels + 1), "row \(y), shift \(pixels)")
        }
    }

    @Test func aCopyBetweenDifferentFormatsDoesNothing() throws {
        let source = try #require(TerminalBackingStore(format: Self.format(surface: false)))
        let target = try #require(TerminalBackingStore(format: Self.format(surface: true)))
        try Self.paintRows(source)
        target.copy(from: source, shiftedUpByPixels: 1)
        #expect(try Self.rowLevel(target, 0) == 0)
    }
}
