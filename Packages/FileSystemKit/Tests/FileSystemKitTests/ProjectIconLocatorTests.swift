@testable import FileSystemKit
import Foundation
import Testing

/// `ProjectIconLocator` over fixture project folders in a temporary directory: the places' order, the depth and
/// listing limits, symbolic links leading outside the folder, and a folder without an icon.
struct ProjectIconLocatorTests {
    private static let pixelSize = 256
    private let locator = ProjectIconLocator()

    private func candidates(_ directory: TemporaryDirectory, locator: ProjectIconLocator? = nil) -> [String] {
        (locator ?? self.locator).candidates(in: directory.url, pixelSize: Self.pixelSize).map(directory.relative)
    }

    @Test func aFolderWithoutAnIconHasNoCandidates() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeFile("README.md", contents: "notes")
        try directory.makeDirectory("src/lib")
        #expect(candidates(directory).isEmpty)
    }

    @Test func placesComeInTheirOrder() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.touch("logo.png", in: directory)
        try ProjectIconFixture.touch("android/app/src/main/res/mipmap-hdpi/ic_launcher.png", in: directory)
        try ProjectIconFixture.touch("public/favicon.ico", in: directory)
        try ProjectIconFixture.touch("Lantern.icns", in: directory)
        try ProjectIconFixture.writeIconSet(
            "Lantern/Assets.xcassets/AppIcon.appiconset", entries: [("icon_512.png", "512x512", "1x")], in: directory
        )
        try ProjectIconFixture.touch("Lantern/Assets.xcassets/AppIcon.appiconset/icon_512.png", in: directory)
        #expect(candidates(directory) == [
            "Lantern/Assets.xcassets/AppIcon.appiconset/icon_512.png",
            "Lantern.icns",
            "public/favicon.ico",
            "android/app/src/main/res/mipmap-hdpi/ic_launcher.png",
            "logo.png",
        ])
    }

    @Test func theIconSetOffersTheSmallestLargeEnoughImageFirstThenTheLargest() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let set = "App/Resources/Assets.xcassets/AppIcon.appiconset"
        try ProjectIconFixture.writeIconSet(set, entries: [
            ("icon_16.png", "16x16", "1x"), ("icon_128@2x.png", "128x128", "2x"), ("icon_512@2x.png", "512x512", "2x"),
            ("../../escape.png", "1024x1024", "1x"),
        ], in: directory)
        for name in ["icon_16.png", "icon_128@2x.png", "icon_512@2x.png"] {
            try ProjectIconFixture.touch("\(set)/\(name)", in: directory)
        }
        try ProjectIconFixture.touch("App/escape.png", in: directory)
        #expect(candidates(directory) == [
            "\(set)/icon_128@2x.png", "\(set)/icon_512@2x.png", "\(set)/icon_16.png",
        ])
    }

    @Test func anAppIconSetComesBeforeOtherIconSetsAndTheShallowestCatalogWins() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        for set in ["ios/Runner/Assets.xcassets/AAA.appiconset", "ios/Runner/Assets.xcassets/AppIcon.appiconset",
                    "Shallow.xcassets/Beta.appiconset"]
        {
            try ProjectIconFixture.writeIconSet(set, entries: [("i.png", "64x64", "1x")], in: directory)
            try ProjectIconFixture.touch("\(set)/i.png", in: directory)
        }
        #expect(candidates(directory).first == "Shallow.xcassets/Beta.appiconset/i.png")
        try FileManager.default.removeItem(at: directory.url.appending(path: "Shallow.xcassets"))
        #expect(candidates(directory).first == "ios/Runner/Assets.xcassets/AppIcon.appiconset/i.png")
    }

    @Test func catalogsAndIcnsFilesTooDeepOrInSkippedFoldersAreNotFound() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        for set in ["a/b/c/Deep.xcassets/AppIcon.appiconset", "node_modules/kit/Kit.xcassets/AppIcon.appiconset",
                    ".hidden/Hidden.xcassets/AppIcon.appiconset"]
        {
            try ProjectIconFixture.writeIconSet(set, entries: [("i.png", "64x64", "1x")], in: directory)
            try ProjectIconFixture.touch("\(set)/i.png", in: directory)
        }
        try directory.makeDirectory("tools/nested")
        try ProjectIconFixture.touch("tools/nested/Deep.icns", in: directory)
        try ProjectIconFixture.touch("node_modules/Dependency.icns", in: directory)
        try ProjectIconFixture.touch("build/Lantern.icns", in: directory)
        #expect(candidates(directory) == ["build/Lantern.icns"])
    }

    @Test func theListingBudgetBoundsTheSearch() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        for index in 0 ..< 5 {
            try directory.makeDirectory("folder\(index)")
        }
        let set = "zeta/Assets.xcassets/AppIcon.appiconset"
        try ProjectIconFixture.writeIconSet(set, entries: [("i.png", "64x64", "1x")], in: directory)
        try ProjectIconFixture.touch("\(set)/i.png", in: directory)
        try ProjectIconFixture.touch("logo.png", in: directory)
        #expect(candidates(directory).first == "\(set)/i.png")
        let bounded = ProjectIconLocator(maxFoldersListed: 3)
        #expect(candidates(directory, locator: bounded) == ["logo.png"])
    }

    @Test func aSymbolicLinkLeadingOutsideTheFolderIsNotACandidate() throws {
        let outside = try TemporaryDirectory()
        defer { outside.remove() }
        try ProjectIconFixture.touch("favicon.png", in: outside)
        try ProjectIconFixture.touch("public/apple-touch-icon.png", in: outside)
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try directory.makeSymlink("favicon.png", destination: outside.url.appending(path: "favicon.png").path)
        try directory.makeSymlink("public", destination: outside.url.appending(path: "public").path)
        try ProjectIconFixture.touch("brand/mark.png", in: directory)
        try directory.makeSymlink("logo.png", destination: "brand/mark.png")
        #expect(candidates(directory) == ["logo.png"])
    }

    @Test func androidIconsComeDensestFirst() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let res = "android/app/src/main/res"
        for folder in ["mipmap-hdpi", "mipmap-xxxhdpi", "mipmap-anydpi-v26", "mipmap-xhdpi", "drawable-xxxhdpi"] {
            try directory.makeDirectory("\(res)/\(folder)")
            if folder != "mipmap-anydpi-v26" {
                try ProjectIconFixture.touch("\(res)/\(folder)/ic_launcher.png", in: directory)
            }
        }
        #expect(candidates(directory) == [
            "\(res)/mipmap-xxxhdpi/ic_launcher.png", "\(res)/mipmap-xhdpi/ic_launcher.png",
            "\(res)/mipmap-hdpi/ic_launcher.png",
        ])
    }

    @Test func webPlacesGoFolderByFolderInNameOrder() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        try ProjectIconFixture.touch("src/app/favicon.ico", in: directory)
        try ProjectIconFixture.touch("app/icon.svg", in: directory)
        try ProjectIconFixture.touch("public/favicon.ico", in: directory)
        try ProjectIconFixture.touch("public/apple-touch-icon.png", in: directory)
        try ProjectIconFixture.touch("assets/icon.png", in: directory)
        #expect(candidates(directory) == [
            "public/apple-touch-icon.png", "public/favicon.ico", "app/icon.svg", "src/app/favicon.ico",
            "assets/icon.png",
        ])
    }
}
