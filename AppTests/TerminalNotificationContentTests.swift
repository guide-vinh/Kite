import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 50 W4: the notification's text in English and Vietnamese; never any command text.
struct TerminalNotificationContentTests {
    private static func content(
        _ event: TerminalAttentionEvent,
        _ language: String
    ) throws -> TerminalNotificationContent {
        let locale = Locale(identifier: language)
        let bundle = LocalizedBundle.bundle(for: locale)
        return TerminalNotificationContent(
            event: event, projectName: "meadow", tabTitle: "claude", bundle: bundle, locale: locale
        )
    }

    @Test func englishBodies() throws {
        #expect(try Self.content(.bell, "en").title == "meadow — claude")
        #expect(try Self.content(.bell, "en").body == "Bell")
        let finished = try Self.content(.commandFinished(exitStatus: 2, seconds: 45), "en")
        #expect(finished.body == "Command finished (exit 2) after 45 s")
        let message = try Self.content(.message(TerminalAgentMessage(title: "Approval", body: "Edit notes.md?")), "en")
        #expect(message.subtitle == "Approval")
        #expect(message.body == "Edit notes.md?")
        #expect(try Self.content(.message(TerminalAgentMessage(title: nil, body: "")), "en")
            .body == "Needs your attention")
    }

    @Test func vietnameseBodies() throws {
        #expect(try Self.content(.bell, "vi").body == "Chuông")
        #expect(try Self.content(.commandFinished(exitStatus: 0, seconds: 31), "vi").body
            == "Lệnh đã xong (mã thoát 0) sau 31 giây")
        #expect(try Self.content(.message(TerminalAgentMessage(title: nil, body: "")), "vi").body == "Cần bạn chú ý")
    }

    @Test func theTargetRoundTripsThroughUserInfo() {
        let target = TerminalNotificationTarget(
            project: URL(filePath: "/Developer/meadow", directoryHint: .isDirectory),
            tab: UUID()
        )
        #expect(TerminalNotificationTarget(userInfo: target.userInfo) == target)
        #expect(TerminalNotificationTarget(userInfo: ["project": "https://example.invalid/", "tab": UUID().uuidString])
            == nil)
        #expect(TerminalNotificationTarget(userInfo: [:]) == nil)
    }
}
