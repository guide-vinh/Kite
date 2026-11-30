import CoreKit
@testable import FileSystemKit
import Foundation
import Testing
import UniformTypeIdentifiers

/// `FileManagerProjectIconProvider` over fixture project folders: the first decodable icon wins, a broken or too large
/// file is passed over, the result is trimmed and decoded small, and a folder without one has none.
struct FileManagerProjectIconProviderTests {
    private static let limits = ProjectIconLimits(pixelSize: 32, maxFileSize: 512 * 1024, maxPixelCount: 2048 * 2048)
    private let provider = FileManagerProjectIconProvider()

    private func icon(in directory: TemporaryDirectory, limits: ProjectIconLimits = limits) async -> ProjectIcon? {
        await provider.icon(for: directory.url, limits: limits)
    }

    @Test func noIconInAFolderWithoutOne() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("index.html", contents: "<html></html>")
        #expect(await icon(in: directory) == nil)
    }

    @Test func aBrokenImageIsPassedOverForTheNextPlace() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeBroken("Lantern.icns", in: directory)
        try ProjectIconFixture.writeIcon("logo.png", in: directory)
        let found = try #require(await icon(in: directory))
        #expect(directory.relative(found.source) == "logo.png")
    }

    @Test func onlyABrokenImageMeansNoIcon() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeBroken("public/favicon.png", in: directory)
        try ProjectIconFixture.writeBroken("logo.svg", in: directory)
        #expect(await icon(in: directory) == nil)
    }

    @Test func aFileOverTheSizeLimitIsPassedOver() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let large = try ProjectIconFixture.writeIcon("public/apple-touch-icon.png", in: directory, side: 512)
        try ProjectIconFixture.writeIcon("logo.png", in: directory, side: 16)
        let size = try #require(try large.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        let tight = ProjectIconLimits(pixelSize: 32, maxFileSize: Int64(size - 1), maxPixelCount: 2048 * 2048)
        #expect(try directory.relative(#require(await icon(in: directory, limits: tight)).source) == "logo.png")
        let fewPixels = ProjectIconLimits(pixelSize: 32, maxFileSize: 512 * 1024, maxPixelCount: 100 * 100)
        #expect(try directory.relative(#require(await icon(in: directory, limits: fewPixels)).source) == "logo.png")
    }

    @Test func theIconIsTrimmedAndDecodedAtThePixelSize() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeIcon("logo.png", in: directory, side: 512, margin: 64)
        let found = try #require(await icon(in: directory))
        #expect(found.image.width == Self.limits.pixelSize)
        #expect(found.image.height == Self.limits.pixelSize)
    }

    @Test func aSmallIconIsNotScaledUp() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeIcon("logo.png", in: directory, side: 24, margin: 4)
        let found = try #require(await icon(in: directory))
        #expect(found.image.width == 16)
    }

    @Test func aFullyTransparentImageIsNoIcon() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeIcon("logo.png", in: directory, side: 16, margin: 8)
        #expect(await icon(in: directory) == nil)
    }

    @Test func anICOFileGivesItsLargestFrame() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeIcon(
            "public/favicon.ico", in: directory, side: 16, type: UTType(filenameExtension: "ico") ?? .png,
            extraSides: [48, 32]
        )
        let found = try #require(await icon(in: directory))
        #expect(found.image.width == Self.limits.pixelSize)
    }

    @Test func anSVGIsRasterized() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.writeSVG("app/icon.svg", in: directory)
        let found = try #require(await icon(in: directory))
        #expect(directory.relative(found.source) == "app/icon.svg")
        #expect(found.image.width == Self.limits.pixelSize)
    }

    @Test func anAssetCatalogIconIsFound() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let set = "Lantern/Assets.xcassets/AppIcon.appiconset"
        try ProjectIconFixture.writeIconSet(
            set, entries: [("small.png", "16x16", "1x"), ("large.png", "64x64", "2x")], in: directory
        )
        try ProjectIconFixture.writeIcon("\(set)/small.png", in: directory, side: 16)
        try ProjectIconFixture.writeIcon("\(set)/large.png", in: directory, side: 128)
        try ProjectIconFixture.writeIcon("logo.png", in: directory)
        let found = try #require(await icon(in: directory))
        #expect(directory.relative(found.source) == "\(set)/large.png")
    }

    @Test(arguments: [
        (["Sources/Lantern/Views"], false), ([""], true), (["public"], true), (["src/app"], true),
        (["Lantern/Assets.xcassets/AppIcon.appiconset"], true), (["android/app/src/main/res/mipmap-hdpi"], true),
        (["a/b/c"], false), (["a/b"], true),
    ])
    func eventsNearAnIconPlaceMayChangeTheIcon(folders: [String], expected: Bool) {
        let root = URL(filePath: "/Projects/lantern", directoryHint: .isDirectory)
        let directories = Set(folders.map { $0.isEmpty ? root : root.appending(path: $0, directoryHint: .isDirectory) })
        let event = FileChangeEvent(directories: directories, gitMetadataChanged: false, requiresRescan: false)
        #expect(provider.mayChangeIcon(event, root: root) == expected)
        let outside = FileChangeEvent(
            directories: [URL(filePath: "/Projects/other")], gitMetadataChanged: false, requiresRescan: false
        )
        #expect(!provider.mayChangeIcon(outside, root: root))
        let rescan = FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true)
        #expect(provider.mayChangeIcon(rescan, root: root))
    }
}
