import CoreGraphics
import CoreKit
import FileSystemKit
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

/// `ImageIOImageFileLoader` against images written into a temporary directory.
struct ImageIOImageFileLoaderTests {
    private static let roomy = ImageFileLimits(maxFileSize: 1024 * 1024, maxPixelCount: 1_000_000)
    private let loader = ImageIOImageFileLoader()

    /// Writes a `width` × `height` image of `type` (a solid color) and returns its URL.
    private static func writeImage(
        width: Int,
        height: Int,
        type: UTType = .png,
        named name: String,
        in directory: TemporaryDirectory
    ) throws -> URL {
        let url = directory.url.appending(path: name, directoryHint: .notDirectory)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: info
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 0.5))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let destination = try #require(
            CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return url
    }

    private static func decoded(_ result: ImageFileLoadResult) throws -> DecodedImage {
        guard case let .image(image) = result else {
            Issue.record("expected an image, got \(result)")
            throw CancellationError()
        }
        return image
    }

    @Test(arguments: [UTType.png, .jpeg, .tiff, .gif, .bmp, .heic])
    func decodesCommonFormatsWithTheirPixelSize(type: UTType) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try Self.writeImage(width: 40, height: 24, type: type, named: "sample image 🪁", in: directory)
        let image = try await Self.decoded(loader.load(url, limits: Self.roomy))
        #expect(image.pixelWidth == 40)
        #expect(image.pixelHeight == 24)
        let size = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        #expect(image.fileSize == Int64(size))
    }

    @Test func overTheFileSizeLimitIsNotDecoded() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try Self.writeImage(width: 40, height: 24, named: "big.png", in: directory)
        let size = try #require(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        let limits = ImageFileLimits(maxFileSize: Int64(size) - 1, maxPixelCount: 1_000_000)
        #expect(await loader.load(url, limits: limits) == .tooLarge)
        let exact = ImageFileLimits(maxFileSize: Int64(size), maxPixelCount: 1_000_000)
        #expect(try await Self.decoded(loader.load(url, limits: exact)).pixelWidth == 40)
    }

    @Test func overThePixelLimitIsNotDecoded() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try Self.writeImage(width: 40, height: 24, named: "wide.png", in: directory)
        let under = ImageFileLimits(maxFileSize: 1024 * 1024, maxPixelCount: 40 * 24 - 1)
        #expect(await loader.load(url, limits: under) == .tooLarge)
        let exact = ImageFileLimits(maxFileSize: 1024 * 1024, maxPixelCount: 40 * 24)
        #expect(try await Self.decoded(loader.load(url, limits: exact)).pixelHeight == 24)
    }

    @Test func badDataAndEmptyFilesAreUndecodable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let garbage = try directory.makeFile("broken.png", contents: "not a picture at all")
        let empty = try directory.makeFile("empty.png")
        #expect(await loader.load(garbage, limits: Self.roomy) == .undecodable)
        #expect(await loader.load(empty, limits: Self.roomy) == .undecodable)
    }

    @Test func missingFilesFoldersAndRemoteURLsAreUnreadable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let folder = try directory.makeDirectory("pictures.png")
        let missing = directory.url.appending(path: "gone.png", directoryHint: .notDirectory)
        let remote = try #require(URL(string: "https://example.invalid/logo.png"))
        #expect(await loader.load(folder, limits: Self.roomy) == .unreadable)
        #expect(await loader.load(missing, limits: Self.roomy) == .unreadable)
        #expect(await loader.load(remote, limits: Self.roomy) == .unreadable)
    }

    @Test func aSymbolicLinkIsReadAsItsTarget() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let target = try Self.writeImage(width: 8, height: 6, named: "target.png", in: directory)
        let link = try directory.makeSymlink("link.png", destination: target.path(percentEncoded: false))
        #expect(try await Self.decoded(loader.load(link, limits: Self.roomy)).pixelWidth == 8)
    }
}
