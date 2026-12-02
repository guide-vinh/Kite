import CoreGraphics
import CoreKit
import FileSystemKit
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

/// `ImageIOImageDataDecoder` on image bytes made in memory.
struct ImageIOImageDataDecoderTests {
    private static let roomy = ImageFileLimits(maxFileSize: 1024 * 1024, maxPixelCount: 1_000_000)
    private let decoder = ImageIOImageDataDecoder()

    private static func imageData(width: Int, height: Int, type: UTType = .png) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data as CFMutableData, type.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private static func decoded(_ result: ImageFileLoadResult) throws -> DecodedImage {
        guard case let .image(image) = result else {
            Issue.record("not decoded: \(result)")
            throw CancellationError()
        }
        return image
    }

    @Test(arguments: [UTType.png, .jpeg])
    func fullSizeKeepsThePixelSize(type: UTType) async throws {
        let data = try Self.imageData(width: 40, height: 24, type: type)
        let image = try await Self.decoded(decoder.decode(data, maxPixelSize: nil, limits: Self.roomy))
        #expect((image.pixelWidth, image.pixelHeight) == (40, 24))
        #expect(image.fileSize == Int64(data.count))
    }

    @Test func aThumbnailIsDownscaledToItsLongestSide() async throws {
        let data = try Self.imageData(width: 400, height: 100)
        let image = try await Self.decoded(decoder.decode(data, maxPixelSize: 80, limits: Self.roomy))
        #expect((image.pixelWidth, image.pixelHeight) == (80, 20))
    }

    @Test func aSmallImageIsNeverUpscaled() async throws {
        let data = try Self.imageData(width: 30, height: 20)
        let image = try await Self.decoded(decoder.decode(data, maxPixelSize: 640, limits: Self.roomy))
        #expect((image.pixelWidth, image.pixelHeight) == (30, 20))
    }

    @Test func limitsAreCheckedBeforeDecoding() async throws {
        let data = try Self.imageData(width: 40, height: 24)
        let fewBytes = ImageFileLimits(maxFileSize: Int64(data.count - 1), maxPixelCount: 1_000_000)
        let fewPixels = ImageFileLimits(maxFileSize: 1024 * 1024, maxPixelCount: 40 * 24 - 1)
        #expect(await decoder.decode(data, maxPixelSize: nil, limits: fewBytes) == .tooLarge)
        #expect(await decoder.decode(data, maxPixelSize: nil, limits: fewPixels) == .tooLarge)
    }

    @Test func emptyAndBadBytesAreUndecodable() async {
        #expect(await decoder.decode(Data(), maxPixelSize: nil, limits: Self.roomy) == .undecodable)
        #expect(await decoder.decode(Data("not a picture".utf8), maxPixelSize: 10, limits: Self.roomy) == .undecodable)
    }
}
