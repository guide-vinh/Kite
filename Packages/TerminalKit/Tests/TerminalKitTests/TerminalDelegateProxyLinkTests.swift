import AppKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// `requestOpenLink` on the proxy: only a ⌘ left-mouse-up with a safe link reaches the opener, and the view's own
/// implementation (which opens any scheme with `NSWorkspace`) is never called.
@MainActor
struct TerminalDelegateProxyLinkTests {
    private static let safeLink = "https://example.com/docs"

    private struct Fixture {
        let proxy: TerminalDelegateProxy
        let opener: SpyLinkOpener
        let target: SpyTerminalDelegate
        let source: TerminalView
    }

    private func makeFixture(event: NSEvent?) -> Fixture {
        let opener = SpyLinkOpener()
        let target = SpyTerminalDelegate()
        let proxy = TerminalDelegateProxy(
            target: target,
            linkOpener: opener,
            logger: TerminalTestSupport.logger,
            currentEvent: { event }
        )
        return Fixture(proxy: proxy, opener: opener, target: target, source: TerminalView(frame: .zero))
    }

    private func mouseEvent(_ type: NSEvent.EventType, modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 0
        ))
    }

    private func request(_ link: String, on fixture: Fixture) {
        fixture.proxy.requestOpenLink(source: fixture.source, link: link, params: [:])
    }

    @Test func commandMouseUpOnHttpsOpensOnceWithoutReachingTheView() throws {
        let fixture = try makeFixture(event: mouseEvent(.leftMouseUp, modifiers: .command))
        request(Self.safeLink, on: fixture)
        let expected = try #require(URL(string: Self.safeLink))
        #expect(fixture.opener.opened == [expected])
        #expect(fixture.target.requestOpenLinkCalls == 0)
    }

    @Test func commandWithOtherModifiersStillCounts() throws {
        let fixture = try makeFixture(event: mouseEvent(.leftMouseUp, modifiers: [.command, .shift]))
        request(Self.safeLink, on: fixture)
        #expect(fixture.opener.opened.count == 1)
    }

    @Test(arguments: [NSEvent.ModifierFlags(), .option, .control, .shift])
    func mouseUpWithoutCommandOpensNothing(modifiers: NSEvent.ModifierFlags) throws {
        let fixture = try makeFixture(event: mouseEvent(.leftMouseUp, modifiers: modifiers))
        request(Self.safeLink, on: fixture)
        #expect(fixture.opener.opened.isEmpty)
        #expect(fixture.target.requestOpenLinkCalls == 0)
    }

    @Test func noCurrentEventOpensNothing() {
        let fixture = makeFixture(event: nil)
        request(Self.safeLink, on: fixture)
        #expect(fixture.opener.opened.isEmpty)
        #expect(fixture.target.requestOpenLinkCalls == 0)
    }

    @Test(arguments: [NSEvent.EventType.leftMouseDown, .rightMouseUp, .otherMouseUp, .leftMouseDragged])
    func otherMouseEventsWithCommandOpenNothing(type: NSEvent.EventType) throws {
        let fixture = try makeFixture(event: mouseEvent(type, modifiers: .command))
        request(Self.safeLink, on: fixture)
        #expect(fixture.opener.opened.isEmpty)
        #expect(fixture.target.requestOpenLinkCalls == 0)
    }

    @Test func keyEventWithCommandOpensNothing() throws {
        let keyDown = try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: .command,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "o",
            charactersIgnoringModifiers: "o",
            isARepeat: false,
            keyCode: 0
        ))
        let fixture = makeFixture(event: keyDown)
        request(Self.safeLink, on: fixture)
        #expect(fixture.opener.opened.isEmpty)
    }

    @Test(arguments: ["javascript:alert(1)", "file:///bin/sh", "x-apple.systempreferences:", "example.com", ""])
    func commandClickOnUnsafeLinkOpensNothing(link: String) throws {
        let fixture = try makeFixture(event: mouseEvent(.leftMouseUp, modifiers: .command))
        request(link, on: fixture)
        #expect(fixture.opener.opened.isEmpty)
        #expect(fixture.target.requestOpenLinkCalls == 0)
    }

    /// The installed proxy of a real session never forwards to the `LocalProcessTerminalView` (whose implementation
    /// would call `NSWorkspace.shared.open`): with a spy as forwarding target, nothing arrives there.
    @Test func sessionProxyNeverForwardsLinksToTheView() throws {
        let opener = SpyLinkOpener()
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration, linkOpener: opener)
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        session.delegateProxy.requestOpenLink(source: session.terminalView, link: Self.safeLink, params: [:])
        #expect(spy.requestOpenLinkCalls == 0)
        #expect(opener.opened.isEmpty) // A test has no current ⌘ mouse-up event.
    }
}
