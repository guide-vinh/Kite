import Foundation

/// An image's pixel size read from its first bytes: a PNG's IHDR chunk or a JPEG's SOF segment. Pure; nothing is
/// decoded.
struct ImageHeaderPixelSize: Sendable, Equatable {
    let width: Int
    let height: Int

    private static let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    /// PNG: 8-byte signature, IHDR length and type (8), then width and height (4 bytes each, big-endian).
    private static let pngWidthOffset = 16
    private static let pngHeaderBytes = 24
    /// JPEG start-of-frame markers (baseline, progressive, …), which hold the size; not DHT (C4), JPG (C8), DAC (CC).
    private static let jpegFrameMarkers: Set<UInt8> = [
        0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
    ]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    /// Nil when the bytes are neither a PNG nor a JPEG, or the size is past them.
    init?(header data: Data) {
        let bytes = [UInt8](data)
        guard let size = Self.png(bytes) ?? Self.jpeg(bytes), size.width > 0, size.height > 0 else {
            return nil
        }
        self = size
    }

    private static func png(_ bytes: [UInt8]) -> Self? {
        guard bytes.count >= pngHeaderBytes, Array(bytes.prefix(pngSignature.count)) == pngSignature else {
            return nil
        }
        return Self(
            width: bigEndian(bytes, at: pngWidthOffset, count: 4), height: bigEndian(
                bytes,
                at: pngWidthOffset + 4,
                count: 4
            )
        )
    }

    /// Walks the JPEG segments (marker, 2-byte length) to the first start-of-frame: precision (1), height (2),
    /// width (2).
    private static func jpeg(_ bytes: [UInt8]) -> Self? {
        guard bytes.count > 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else {
            return nil
        }
        var index = 2
        while index + 3 < bytes.count {
            guard bytes[index] == 0xFF else {
                return nil
            }
            let marker = bytes[index + 1]
            if marker == 0xFF {
                index += 1
                continue
            }
            if marker == 0x01 || (0xD0 ... 0xD7).contains(marker) {
                index += 2
                continue
            }
            if jpegFrameMarkers.contains(marker) {
                guard index + 8 < bytes.count else {
                    return nil
                }
                return Self(
                    width: bigEndian(bytes, at: index + 7, count: 2),
                    height: bigEndian(bytes, at: index + 5, count: 2)
                )
            }
            index += 2 + bigEndian(bytes, at: index + 2, count: 2)
        }
        return nil
    }

    private static func bigEndian(_ bytes: [UInt8], at offset: Int, count: Int) -> Int {
        bytes[offset ..< offset + count].reduce(0) { $0 << 8 | Int($1) }
    }
}
