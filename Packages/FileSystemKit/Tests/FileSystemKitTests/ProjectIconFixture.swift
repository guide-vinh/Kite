import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

/// Icon files for the project icon tests, written into a temporary project folder.
enum ProjectIconFixture {
    /// Writes a `side` × `side` image of `type`: a solid square inset by `margin` transparent pixels on every side.
    /// `sides` > 1 writes one frame per side (an `.ico` or `.icns` with several sizes).
    @discardableResult
    static func writeIcon(
        _ relativePath: String, in directory: TemporaryDirectory, side: Int = 64, margin: Int = 0,
        type: UTType = .png, extraSides: [Int] = []
    ) throws -> URL {
        let url = directory.url.appending(path: relativePath, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let sides = [side] + extraSides
        let destination = try #require(
            CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, sides.count, nil)
        )
        for frameSide in sides {
            let frameMargin = margin * frameSide / side
            try CGImageDestinationAddImage(destination, image(side: frameSide, margin: frameMargin), nil)
        }
        #expect(CGImageDestinationFinalize(destination))
        return url
    }

    /// A square SVG (a filled circle).
    @discardableResult
    static func writeSVG(_ relativePath: String, in directory: TemporaryDirectory) throws -> URL {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="32" height="32">\
        <circle cx="16" cy="16" r="16" fill="#3366cc"/></svg>
        """
        return try write(Data(svg.utf8), to: relativePath, in: directory)
    }

    /// Bytes that are no image.
    @discardableResult
    static func writeBroken(_ relativePath: String, in directory: TemporaryDirectory) throws -> URL {
        try write(Data("not an image".utf8), to: relativePath, in: directory)
    }

    /// An icon set's `Contents.json` listing `entries` (file name, size, scale).
    static func writeIconSet(
        _ relativePath: String, entries: [(filename: String, size: String, scale: String)],
        in directory: TemporaryDirectory
    ) throws {
        let images = entries.map {
            "{\"filename\":\"\($0.filename)\",\"idiom\":\"mac\",\"size\":\"\($0.size)\",\"scale\":\"\($0.scale)\"}"
        }
        let json = "{\"images\":[\(images.joined(separator: ","))],\"info\":{\"version\":1}}"
        try write(Data(json.utf8), to: relativePath + "/Contents.json", in: directory)
    }

    /// An empty file, its folders created.
    static func touch(_ relativePath: String, in directory: TemporaryDirectory) throws {
        try write(Data(), to: relativePath, in: directory)
    }

    @discardableResult
    static func write(_ data: Data, to relativePath: String, in directory: TemporaryDirectory) throws -> URL {
        let url = directory.url.appending(path: relativePath, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: url)
        return url
    }

    private static func image(side: Int, margin: Int) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.9, green: 0.4, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: margin, y: margin, width: side - 2 * margin, height: side - 2 * margin))
        return try #require(context.makeImage())
    }
}

extension TemporaryDirectory {
    /// The path of `url` relative to this folder ("" for the folder itself).
    func relative(_ url: URL) -> String {
        let rootPath = url.standardizedFileURL.path(percentEncoded: false)
        let base = self.url.standardizedFileURL.path(percentEncoded: false)
        let trimmedBase = base.hasSuffix("/") ? base : base + "/"
        return rootPath.hasPrefix(trimmedBase) ? String(rootPath.dropFirst(trimmedBase.count)) : rootPath
    }
}
