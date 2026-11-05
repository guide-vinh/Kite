import AppKit
@testable import TerminalKit
import Testing

/// Announcements of new output from a real grid view (brief T15 Scope 3 and Additions): only while VoiceOver runs
/// (the seam) and the view is on screen, in the key window and first responder; rate-limited, capped, without the
/// echo of typing.
@MainActor
struct GridAccessibilityAnnouncementTests {
    private static let interval = TerminalKitTiming.accessibilityNotifyInterval

    /// A focused view on screen with VoiceOver running, tracking from a first frame.
    private static func focused(columns: Int = 40, rows: Int = 8) throws -> (RealCycleHost, AccessibilityProbe) {
        let host = try RealCycleHost(columns: columns, rows: rows)
        let probe = AccessibilityProbe(view: host.view)
        probe.isVoiceOverRunning = true
        host.view.isWindowKey = { _ in true }
        host.window.makeFirstResponder(host.view)
        host.feed("start\r\n")
        probe.advance(.seconds(1))
        return (host, probe)
    }

    @Test func newOutputIsAnnouncedAtMediumPriority() throws {
        let (host, probe) = try Self.focused()
        defer { host.close() }
        #expect(host.view.isAnnouncingOutput)
        host.feed("one\r\ntwo\r\n$ ")
        let medium = NSAccessibilityPriorityLevel.medium.rawValue
        #expect(probe.posts.filter { $0.notification == .announcementRequested } == [
            AccessibilityPost(notification: .announcementRequested, announcement: "one\ntwo\n$", priority: medium),
        ])
    }

    @Test func outputWithinTheIntervalIsCoalescedIntoOneTrailingAnnouncement() throws {
        let (host, probe) = try Self.focused()
        defer { host.close() }
        host.feed("a\r\n")
        #expect(probe.announcements == ["a"])
        for line in ["b", "c", "d"] {
            probe.advance(.milliseconds(50))
            host.feed(line + "\r\n")
        }
        #expect(probe.announcements == ["a"])
        probe.advance(Self.interval)
        probe.runScheduled()
        #expect(probe.announcements == ["a", "b\nc\nd"])
    }

    @Test func theEchoOfTypingIsNotAnnounced() throws {
        let (host, probe) = try Self.focused()
        defer { host.close() }
        host.feed("$ ")
        probe.advance(.seconds(1))
        probe.runScheduled()
        let before = probe.announcements
        host.view.send(Array("ls".utf8))
        probe.advance(.milliseconds(10))
        host.feed("ls")
        host.view.send([0x0D])
        probe.advance(.milliseconds(10))
        host.feed("\r\n")
        #expect(probe.announcements == before, "the typed line and its echo are not announced")
        probe.advance(.seconds(1))
        host.feed("file.txt\r\n$ ")
        probe.advance(Self.interval)
        probe.runScheduled()
        #expect(probe.announcements == before + ["file.txt\n$"])
    }

    @Test func nothingIsCollectedWhileVoiceOverIsOff() throws {
        let (host, probe) = try Self.focused()
        defer { host.close() }
        probe.isVoiceOverRunning = false
        host.feed("secret\r\n$ ")
        #expect(probe.announcements.isEmpty)
        #expect(host.view.accessibility.announcer == TerminalAccessibilityAnnouncer(), "nothing was collected")
        #expect(probe.count(.valueChanged) >= 1, "the value change is still posted")
    }

    @Test(arguments: ["hidden", "covered", "not key", "not first responder"])
    func nothingIsAnnouncedFromAViewThatIsNotOnScreenOrNotFocused(condition: String) throws {
        let (host, probe) = try Self.focused()
        defer { host.close() }
        switch condition {
        case "hidden": host.view.isHidden = true
        case "covered": host.view.isWindowVisible = { _ in false }
        case "not key": host.view.isWindowKey = { _ in false }
        default: host.window.makeFirstResponder(nil)
        }
        #expect(!host.view.isAnnouncingOutput)
        let valueChangesBefore = probe.count(.valueChanged)
        probe.advance(.seconds(1))
        host.feed("output\r\n$ ")
        probe.advance(Self.interval)
        probe.runScheduled()
        #expect(probe.announcements.isEmpty, "\(condition)")
        #expect(probe.count(.valueChanged) == valueChangesBefore + 1, "\(condition): valueChanged is still posted")
    }

    @Test func theAnnouncementIsCappedAtAClusterBoundary() throws {
        let (host, probe) = try Self.focused(columns: 120, rows: 20)
        defer { host.close() }
        let nfd = "e\u{0302}\u{0301}"
        let line = String(repeating: nfd, count: 100)
        host.feed(Array(repeating: line, count: 10).joined(separator: "\r\n") + "\r\n")
        let text = try #require(probe.announcements.first)
        #expect(text.count == TerminalKitLimits.maxAccessibilityAnnouncementLength)
        #expect(text.allSatisfy { $0 == Character(nfd) || $0 == "\n" })
        #expect(text.last.map(\.unicodeScalars.count) == 3, "the cut falls between clusters")
    }
}
