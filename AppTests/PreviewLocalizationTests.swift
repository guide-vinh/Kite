import CoreGraphics
import CoreKit
import Foundation
@testable import Kite
import Testing

/// The `Preview` string table (Markdown and image previews) ships complete English and Vietnamese tables, and its
/// formatted texts read in both: the image size info, the external-link questions and the image reasons.
struct PreviewLocalizationTests {
    private static let en = Locale(identifier: "en_US")
    private static let vi = Locale(identifier: "vi_VN")

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Preview", ofType: "strings", inDirectory: nil, forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyEnglishKeyExistsInVietnameseTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(english.count == 20)
        #expect(Set(english.keys) == Set(vietnamese.keys))
        let same = english.keys.filter { english[$0] == vietnamese[$0] }
        #expect(same.isEmpty, "untranslated: \(same)")
        #expect(english.allSatisfy { !$0.value.isEmpty && $0.value != $0.key })
    }

    @Test func imageSizeInfoInBothLanguages() throws {
        let image = try DecodedImage(image: FakeImageFileLoader.image(width: 1024, height: 768), fileSize: 48213)
        let english = try ImagePreviewText.info(image, bundle: LocalizationBundle.bundle(for: "en"), locale: Self.en)
        let vietnamese = try ImagePreviewText.info(image, bundle: LocalizationBundle.bundle(for: "vi"), locale: Self.vi)
        #expect(english == "1,024 × 768 pixels, 48 kB")
        #expect(vietnamese.hasPrefix("1.024 × 768 điểm ảnh, "), "\(vietnamese)")
        #expect(ImagePreviewText.zoom(1.5, locale: Self.en) == "150%")
        #expect(ImagePreviewText.zoom(0.25, locale: Self.en) == "25%")
    }

    @Test func externalLinkQuestionsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let web = try ExternalLinkPrompt(url: #require(URL(string: "https://example.org/docs?a=1")))
        let mail = try ExternalLinkPrompt(url: #require(URL(string: "mailto:team@example.org")))
        #expect(web.title(bundle: english, locale: Self.en) == "Open example.org in your browser?")
        #expect(web.title(bundle: vietnamese, locale: Self.vi) == "Mở example.org trong trình duyệt?")
        #expect(mail.title(bundle: english, locale: Self.en) == "Write to team@example.org in your mail app?")
        #expect(mail.title(bundle: vietnamese, locale: Self.vi) == "Viết thư cho team@example.org trong ứng dụng thư?")
        #expect(web.message == "https://example.org/docs?a=1")
    }

    @Test func imageReasonsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let problems: [MarkdownImageProblem] = [.remote, .outsideProject, .unreadable, .tooLarge]
        let englishTexts = problems.map { $0.message(bundle: english, locale: Self.en) }
        let vietnameseTexts = problems.map { $0.message(bundle: vietnamese, locale: Self.vi) }
        #expect(Set(englishTexts).count == problems.count)
        #expect(Set(vietnameseTexts).count == problems.count)
        #expect(englishTexts[0] == "Images from the internet are never loaded.")
        #expect(vietnameseTexts[0] == "Kite không bao giờ tải ảnh từ internet.")
    }
}
