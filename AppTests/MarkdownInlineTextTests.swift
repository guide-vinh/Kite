import Foundation
@testable import Kite
import SwiftUI
import Testing

/// `MarkdownInlineText`: inline syntax becomes attributes, code spans take the code font, raw HTML stays its literal
/// text, inline images show only their alt text with the "image not loaded" mark, and links keep their destination.
struct MarkdownInlineTextTests {
    private static let codeFont = Font.system(size: 12, design: .monospaced)

    private static func render(_ source: String) throws -> AttributedString {
        try MarkdownInlineText.attributed(
            source, codeFont: codeFont, secondaryColor: .secondary, bundle: LocalizationBundle.bundle(for: "en"),
            locale: Locale(identifier: "en_US")
        )
    }

    @Test func emphasisStrongAndCode() throws {
        let text = try Self.render("a *b* **c** `d`")
        #expect(String(text.characters) == "a b c d")
        let code = try #require(text.runs.first { String(text[$0.range].characters) == "d" })
        #expect(code.font == Self.codeFont)
        let strong = try #require(text.runs.first { String(text[$0.range].characters) == "c" })
        #expect(strong.inlinePresentationIntent?.contains(.stronglyEmphasized) == true)
    }

    @Test func rawHTMLStaysLiteralText() throws {
        let text = try Self.render("<b>bold</b> <img src=\"https://example.invalid/x.png\">")
        #expect(String(text.characters) == "<b>bold</b> <img src=\"https://example.invalid/x.png\">")
        #expect(text.runs.allSatisfy { $0.imageURL == nil && $0.link == nil })
    }

    @Test func inlineImagesShowTheirAltTextAndAreNeverLoaded() throws {
        let text = try Self.render("See ![diagram](https://example.invalid/d.png) here")
        #expect(String(text.characters) == "See diagram (image not loaded) here")
        #expect(text.runs.allSatisfy { $0.imageURL == nil })
    }

    @Test func linksKeepTheirDestination() throws {
        let text = try Self.render("[guide](docs/guide.md) and [site](https://example.org) and [top](#top)")
        let links = text.runs.compactMap(\.link).map(\.absoluteString)
        #expect(links == ["docs/guide.md", "https://example.org", "#top"])
    }
}
