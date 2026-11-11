import Foundation
@testable import Kite
import Testing

/// `ImagePreviewFormat`: the common image extensions in any case; SVG and everything else are not images here.
struct ImagePreviewFormatTests {
    private static func format(_ name: String) -> ImagePreviewFormat? {
        ImagePreviewFormat(url: URL(filePath: "/work/kite-notes/\(name)", directoryHint: .notDirectory))
    }

    @Test func commonFormatsInAnyCase() {
        let expected: [(String, ImagePreviewFormat)] = [
            ("a.png", .png), ("b.PNG", .png), ("c.jpg", .jpeg), ("d.JPEG", .jpeg), ("e.gif", .gif),
            ("f.heic", .heic), ("g.tif", .tiff), ("h.tiff", .tiff), ("i.bmp", .bmp), ("j.webp", .webp),
            ("k.ico", .ico), ("photo 🪁.Jpg", .jpeg),
        ]
        for (name, format) in expected {
            #expect(Self.format(name) == format, "\(name)")
        }
    }

    @Test func otherFilesAreNotImages() {
        for name in ["logo.svg", "notes.md", "png", "archive.png.zip", "Makefile", ".png.bak"] {
            #expect(Self.format(name) == nil, "\(name)")
        }
    }
}
