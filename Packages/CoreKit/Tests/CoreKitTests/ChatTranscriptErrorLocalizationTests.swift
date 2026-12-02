@testable import CoreKit
import Foundation
import Testing

struct ChatTranscriptErrorLocalizationTests {
    static let path = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "Kite chat ü.jsonl")
        .path(percentEncoded: false)
    static let allCases: [ChatTranscriptError] = [
        .notFound(path: path), .permissionDenied(path: path), .unreadable(path: path), .fileRemoved(path: path),
        .contentUnavailable,
    ]

    static func message(_ error: ChatTranscriptError, language: String) throws -> String {
        let format = try FileSystemErrorLocalizationTests.bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "ChatErrors")
        #expect(format != error.localizationKey, "missing \(language) text for \(error.localizationKey)")
        return String(format: format, error.displayPath)
    }

    @Test(arguments: allCases)
    func hasEnglishAndVietnameseText(chatError error: ChatTranscriptError) throws {
        let english = try Self.message(error, language: "en")
        let vietnamese = try Self.message(error, language: "vi")
        #expect(!english.isEmpty)
        #expect(english != vietnamese)
        if error != .contentUnavailable {
            #expect(english.contains(error.displayPath))
            #expect(vietnamese.contains(error.displayPath))
        }
    }

    @Test(arguments: allCases)
    func followsTheGivenLocale(chatError error: ChatTranscriptError) throws {
        let english = error.message(locale: Locale(identifier: "en"))
        #expect(error.errorDescription == english, "the test process runs in English")
        #expect(try english == Self.message(error, language: "en"))
        #expect(try error.message(locale: Locale(identifier: "vi")) == Self.message(error, language: "vi"))
    }

    @Test func removedFileNamesTheRetentionSetting() {
        let error = ChatTranscriptError.fileRemoved(path: "/work/s.jsonl")
        #expect(error.message(locale: Locale(identifier: "en")) == "The conversation file “/work/s.jsonl” was removed. "
            + "Claude Code deletes sessions older than its cleanupPeriodDays setting.")
        #expect(error.message(locale: Locale(identifier: "vi")).contains("cleanupPeriodDays"))
    }

    @Test func homeFolderIsAbbreviated() {
        let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: "s.jsonl")
        #expect(ChatTranscriptError.unreadable(path: home.path(percentEncoded: false)).displayPath == "~/s.jsonl")
    }
}
