import Foundation
@testable import Kite
import Testing

/// G9: the line typed into the coordinator's prompt (`HubHandoffPointer`): one sentence with the file's path as one
/// `ShellWord`, EN and VI; a path Kite cannot type gives no line. And why the command is disabled
/// (`HubHandoffUnavailableReason`).
struct HubHandoffPointerTests {
    private static func file(_ hub: String) -> URL {
        URL(filePath: hub, directoryHint: .isDirectory)
            .appending(path: "handoffs/20261118T110640Z-harbor.md", directoryHint: .notDirectory)
    }

    @Test func aPlainPathIsTypedAsIs() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let line = HubHandoffPointer.line(file: Self.file("/Users/sample/hub"), bundle: english)
        #expect(line == "Read the handoff file /Users/sample/hub/handoffs/20261118T110640Z-harbor.md and take over "
            + "that task.")
    }

    @Test func spacesUnicodeAndQuotesAreQuoted() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let line = HubHandoffPointer.line(file: Self.file("/Users/sample/Kite Hub/Dự án's"), bundle: english)
        #expect(
            line == "Read the handoff file '/Users/sample/Kite Hub/Dự án'\\''s/handoffs/20261118T110640Z-harbor.md' "
                + "and take over that task."
        )
    }

    @Test func vietnamese() throws {
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let line = HubHandoffPointer.line(
            file: Self.file("/hub"), bundle: vietnamese, locale: Locale(identifier: "vi")
        )
        #expect(line == "Đọc file bàn giao /hub/handoffs/20261118T110640Z-harbor.md và nhận việc đó.")
    }

    @Test(arguments: ["/Users/sample/back\\slash", "/Users/sample/new\nline", "/Users/sample/bell\u{7}"])
    func aPathKiteCannotTypeGivesNoLine(hub: String) {
        #expect(HubHandoffPointer.line(file: Self.file(hub)) == nil)
        #expect(!HubHandoffPointer.canName(filesIn: URL(filePath: hub, directoryHint: .isDirectory)))
        #expect(HubHandoffUnavailableReason.reason(hubFolderPath: hub, hasAgent: true, isCoordinatorTab: false)
            == .hubPathCannotBeTyped)
    }

    @Test func theReasonsInOrder() {
        typealias Reason = HubHandoffUnavailableReason
        #expect(Reason.reason(hubFolderPath: "", hasAgent: true, isCoordinatorTab: false) == .noHubFolder)
        #expect(Reason.reason(hubFolderPath: "", hasAgent: false, isCoordinatorTab: true) == .noHubFolder)
        #expect(Reason.reason(hubFolderPath: "/hub", hasAgent: true, isCoordinatorTab: true) == .coordinatorTab)
        #expect(Reason.reason(hubFolderPath: "/hub", hasAgent: false, isCoordinatorTab: false) == .noAgent)
        #expect(Reason.reason(hubFolderPath: "/Kite Hub", hasAgent: true, isCoordinatorTab: false) == nil)
    }

    @Test(arguments: ["en", "vi"])
    func everyReasonHasText(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let reasons: [HubHandoffUnavailableReason] = [.noHubFolder, .hubPathCannotBeTyped, .noAgent, .coordinatorTab]
        let texts = reasons.map { $0.text(bundle: bundle, locale: Locale(identifier: language)) }
        #expect(texts.allSatisfy { !$0.hasPrefix("terminal.handoff") && !$0.isEmpty }, "\(texts)")
        #expect(Set(texts).count == reasons.count)
        #expect(texts[0].contains(language == "en" ? "Settings → General" : "Cài đặt → Chung"), "points to Settings")
    }
}
