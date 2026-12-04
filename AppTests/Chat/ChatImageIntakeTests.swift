import AppKit
import Foundation
@testable import Kite
import Testing

/// CHATIMAGE: which images join the composer: PNG, JPEG, GIF and WebP up to `Limits.chatImageMaxBytes`; other files
/// are left to the text view. The pasteboard reader is driven with private pasteboards, never the general one.
@MainActor
struct ChatImageIntakeTests {
    private let png = URL(filePath: "/Users/sample/Shot 1.png")

    @Test func theSizeLimitIsInclusive() {
        let limit = Limits.chatImageMaxBytes
        #expect(ChatImageIntake.file(png, byteCount: limit) == .success(.file(png)))
        #expect(ChatImageIntake.file(png, byteCount: limit + 1) == .failure(.imageTooLarge(maxBytes: limit)))
        let data = Data(count: 11)
        #expect(ChatImageIntake.pasted(data, format: .png, maxBytes: 11) == .success(.pasted(data, .png)))
        #expect(ChatImageIntake.pasted(data, format: .png, maxBytes: 10) == .failure(.imageTooLarge(maxBytes: 10)))
    }

    @Test func onlyTheFourTypesAreTaken() {
        for name in ["a.png", "b.JPG", "c.jpeg", "d.gif", "e.webp"] {
            let url = URL(filePath: "/tmp/\(name)")
            #expect(ChatImageIntake.file(url, byteCount: 1) == .success(.file(url)), "\(name)")
        }
        for name in ["f.heic", "g.tiff", "h.bmp"] {
            #expect(ChatImageIntake.file(URL(filePath: "/tmp/\(name)"), byteCount: 1) == .failure(.imageUnsupported))
        }
        #expect(ChatImageIntake.file(png, byteCount: nil) == .failure(.imageUnsupported), "unreadable size")
        #expect(ChatImageIntake.pasted(Data(), format: .png) == .failure(.imageUnsupported))
    }

    @Test func otherFilesAreLeftToTheTextView() throws {
        #expect(ChatImageIntake.file(URL(filePath: "/tmp/notes.txt"), byteCount: 1) == nil)
        let web = try #require(URL(string: "https://example.com/a.png"))
        #expect(ChatImageIntake.file(web, byteCount: 1) == nil, "not a file")
    }

    @Test func theErrorsReadInBothLanguages() {
        let error = ChatComposerError.imageTooLarge(maxBytes: Limits.chatImageMaxBytes)
        #expect(error.message().contains("MB"))
        let vietnamese = LocalizedBundle.bundle(for: Locale(identifier: "vi"))
        #expect(ChatComposerError.imageUnsupported.message(bundle: vietnamese, locale: Locale(identifier: "vi"))
            .hasPrefix("Chưa thêm"))
    }

    // MARK: Pasteboards

    private func withPasteboard(_ body: (NSPasteboard) -> Void) {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        body(pasteboard)
    }

    /// An invented 1×1 PNG.
    private static func pngData() throws -> Data {
        try #require(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="))
    }

    @Test func pastedPNGBecomesAnImageWithAThumbnail() throws {
        let data = try Self.pngData()
        withPasteboard { pasteboard in
            pasteboard.setData(data, forType: .png)
            #expect(ChatImagePasteboardReader.hasImage(pasteboard))
            guard case let .images(images) = ChatImagePasteboardReader.read(pasteboard) else {
                Issue.record("no image read")
                return
            }
            #expect(images.map(\.source) == [.pasted(data, .png)])
            #expect(images.first?.thumbnail != nil)
        }
    }

    @Test func pastedTIFFIsSentAsPNG() throws {
        let tiff = try #require(NSImage(data: Self.pngData())?.tiffRepresentation)
        withPasteboard { pasteboard in
            pasteboard.setData(tiff, forType: .tiff)
            guard case let .images(images) = ChatImagePasteboardReader.read(pasteboard),
                  case let .pasted(_, format) = images.first?.source
            else {
                Issue.record("no image read")
                return
            }
            #expect(format == .png)
        }
    }

    @Test func textWinsOverAnImage() throws {
        let data = try Self.pngData()
        withPasteboard { pasteboard in
            pasteboard.setString("hello", forType: .string)
            pasteboard.setData(data, forType: .png)
            #expect(ChatImagePasteboardReader.read(pasteboard) == .notImages)
        }
    }

    @Test func aDroppedImageFileIsSentByItsPathWithoutACopy() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ChatImageIntake-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            // `try?`: the test's own temp folder; a leftover is harmless.
            try? FileManager.default.removeItem(at: folder)
        }
        let file = folder.appendingPathComponent("Ảnh chụp.png")
        try Self.pngData().write(to: file)
        withPasteboard { pasteboard in
            pasteboard.writeObjects([file as NSURL])
            guard case let .images(images) = ChatImagePasteboardReader.read(pasteboard) else {
                Issue.record("no image read")
                return
            }
            #expect(images.map(\.source) == [.file(file)])
            #expect(images.first?.fileName == "Ảnh chụp.png")
        }
    }
}
