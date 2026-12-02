import CoreGraphics
import CoreKit
import Foundation
import os

/// `ImageDataDecoding` that turns any bytes into a solid image whose side is the byte count (so tests choose sizes
/// by data length), capped at `maxPixelSize`; empty data is undecodable. Records the sizes asked for.
final class FakeImageDataDecoder: ImageDataDecoding {
    private let asked = OSAllocatedUnfairLock(initialState: [Int?]())

    var maxPixelSizes: [Int?] {
        asked.withLock { $0 }
    }

    func decode(_ data: Data, maxPixelSize: Int?, limits _: ImageFileLimits) async -> ImageFileLoadResult {
        asked.withLock { $0.append(maxPixelSize) }
        guard !data.isEmpty else {
            return .undecodable
        }
        let side = min(data.count, maxPixelSize ?? data.count)
        // `try?`: the fake reports a context it cannot make as an undecodable image.
        guard let image = try? FakeImageFileLoader.image(width: side, height: side) else {
            return .undecodable
        }
        return .image(DecodedImage(image: image, fileSize: Int64(data.count)))
    }
}
