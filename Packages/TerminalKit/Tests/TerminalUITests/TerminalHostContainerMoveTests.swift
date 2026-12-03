import AppKit
@testable import TerminalUI
import Testing

/// A session's view moving between two containers (Kite's terminal panel and editor area, TERMTAB): the new container
/// adopts the same view, the old one never takes it out of the new one, and a container that shows the view again
/// takes it back.
@MainActor
struct TerminalHostContainerMoveTests {
    private static let frame = NSRect(x: 0, y: 0, width: 400, height: 300)

    private func twoContainers() -> (NSWindow, TerminalHostContainerView, TerminalHostContainerView) {
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let content = NSView(frame: Self.frame)
        window.contentView = content
        let panel = TerminalHostContainerView(frame: Self.frame)
        let editorArea = TerminalHostContainerView(frame: Self.frame)
        content.addSubview(panel)
        content.addSubview(editorArea)
        return (window, panel, editorArea)
    }

    @Test func theNewContainerAdoptsTheSameViewAndTheOldOneLetsItBe() {
        let (window, panel, editorArea) = twoContainers()
        defer { window.close() }
        let session = NSView()
        panel.update(hostedView: session, isSelected: true)
        #expect(session.superview === panel)

        editorArea.update(hostedView: session, isSelected: true)
        #expect(session.superview === editorArea)
        #expect(session.frame == editorArea.bounds)

        panel.update(hostedView: nil, isSelected: false) // A stale update of the panel's container.
        #expect(session.superview === editorArea, "never removed from the container that holds it now")
        #expect(panel.hostedView == nil)
    }

    @Test func aContainerShowingTheViewAgainTakesItBack() {
        let (window, panel, editorArea) = twoContainers()
        defer { window.close() }
        let session = NSView()
        panel.update(hostedView: session, isSelected: true)
        editorArea.update(hostedView: session, isSelected: true)
        panel.update(hostedView: session, isSelected: true)
        #expect(session.superview === panel)
    }

    /// LIVEFREE: moving back to the panel, the editor area's container may get one more update while it is hidden; it
    /// must not take the view back from the panel, which would show no terminal until its next update.
    @Test func aHiddenContainersLateUpdateLeavesTheViewWhereItIsShown() {
        let (window, panel, editorArea) = twoContainers()
        defer { window.close() }
        let session = NSView()
        panel.update(hostedView: session, isSelected: true)
        editorArea.update(hostedView: session, isSelected: true)
        panel.update(hostedView: session, isSelected: true)
        editorArea.update(hostedView: session, isSelected: false)
        #expect(session.superview === panel)
    }
}
