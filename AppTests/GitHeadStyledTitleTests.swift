import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The git panel header's HEAD text with the detached hash in a separate (monospaced) font.
struct GitHeadStyledTitleTests {
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")
    private let hashFont = Font.system(size: 12, design: .monospaced)

    private func fontedText(_ title: AttributedString) -> [String] {
        title.runs.compactMap { run in
            run.font == nil ? nil : String(title[run.range].characters)
        }
    }

    @Test(arguments: [("en", "Detached at 1a2b3c4"), ("vi", "Tách rời tại 1a2b3c4")])
    func detachedHashIsTheOnlyRunInTheHashFont(language: String, expected: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = language == "en" ? english : vietnamese
        let title = GitHeadStyledTitle.text(
            for: .detached(shortID: "1a2b3c4"), hashFont: hashFont, bundle: bundle, locale: locale
        )
        #expect(String(title.characters) == expected)
        #expect(fontedText(title) == ["1a2b3c4"])
        let hashRun = try #require(title.runs.first { $0.font != nil })
        #expect(hashRun.font == hashFont)
    }

    @Test func branchAndUnbornTitlesHaveNoFontOverride() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let branch = GitHeadStyledTitle.text(for: .branch(name: "main"), hashFont: hashFont, bundle: bundle)
        let unborn = GitHeadStyledTitle.text(for: .unborn(name: "main"), hashFont: hashFont, bundle: bundle)
        #expect(String(branch.characters) == "main")
        #expect(String(unborn.characters) == "main — No commits yet")
        #expect(fontedText(branch).isEmpty)
        #expect(fontedText(unborn).isEmpty)
    }
}
