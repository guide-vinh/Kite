import AppKit
@testable import Kite
import Testing

/// Review A m6: a window keeps several projects' views (`ProjectSlotHost`), and each project's commit field watches
/// the window's first responder. A field remembers only its own project's views, so a commit that succeeds after a
/// switch gives the keyboard back to the view of its own project that had it, not to the other project's (hidden)
/// view, which before made it fall back.
@MainActor
@Suite(.serialized)
struct CommitFieldProjectResponderTests {
    private static let size = NSSize(width: 400, height: 300)

    /// A project's host as `ProjectSlotHost` makes it, with a focusable view in it.
    private func project(in window: NSWindow) throws -> (host: NSView, view: FocusableView) {
        let host = NSView(frame: NSRect(origin: .zero, size: Self.size))
        host.identifier = ProjectSlotHost.hostIdentifier
        let view = FocusableView(frame: host.bounds)
        host.addSubview(view)
        try #require(window.contentView).addSubview(host)
        return (host, view)
    }

    @Test func theFieldGivesTheKeyboardBackToItsOwnProjectsView() throws {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size), styleMask: .titled, backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let harbor = try project(in: window)
        let meadow = try project(in: window)
        let field = CommitTextView(frame: meadow.host.bounds)
        meadow.host.addSubview(field)

        window.makeFirstResponder(meadow.view) // Meadow shown, its view has the keyboard.
        meadow.host.isHidden = true // Switch to harbor: its view takes the keyboard.
        window.makeFirstResponder(harbor.view)
        window.makeFirstResponder(nil) // Back to meadow, whose restore goes to its commit field.
        harbor.host.isHidden = true
        meadow.host.isHidden = false
        window.makeFirstResponder(field)

        #expect(field.restorePreviousFocus(), "meadow's own view takes the keyboard back")
        #expect(window.firstResponder === meadow.view)
    }
}
