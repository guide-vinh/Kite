import AppKit
@testable import EditorKit
import Foundation
import Testing

struct EditorLocalizationTests {
    static let keys = [
        EditorStrings.textViewKey, EditorStrings.lineNumbersKey, EditorStrings.foldKey, EditorStrings.unfoldKey,
    ]

    private static func text(_ key: String, language: String) throws -> String {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }

    @Test(arguments: keys)
    func accessibilityStringHasEnglishAndVietnamese(key: String) throws {
        let english = try Self.text(key, language: "en")
        let vietnamese = try Self.text(key, language: "vi")
        #expect(english != key)
        #expect(vietnamese != key)
        #expect(!english.isEmpty)
        #expect(english != vietnamese)
    }

    @Test @MainActor func viewsCarryTheAccessibilityLabels() {
        let harness = EditorHarness(text: "x")
        defer { harness.close() }
        #expect(harness.textView.accessibilityLabel() == EditorStrings.textView)
        #expect(harness.controller.gutter.accessibilityLabel() == EditorStrings.lineNumbers)
        #expect([try? Self.text(EditorStrings.textViewKey, language: "en"),
                 try? Self.text(EditorStrings.textViewKey, language: "vi")]
                .contains(EditorStrings.textView))
    }
}
