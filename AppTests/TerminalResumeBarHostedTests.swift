import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// G4, FR-TERM-94: the Resume offer in the real project window (fakes only; no shell starts). Showing it leaves the
/// keyboard in the terminal; one click on Resume (through `NSApp.sendEvent`, as AppKit delivers a real click) types
/// the session's line and the terminal keeps the keyboard; one click on its "×" hides it, also without a focus change.
@MainActor
@Suite(.serialized)
struct TerminalResumeBarHostedTests {
    /// A terminal view that takes the keyboard and accepts the first mouse (the test app is never active).
    private final class TerminalStandIn: NSView {
        override var acceptsFirstResponder: Bool {
            true
        }

        override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
            true
        }
    }

    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let pressDuration: TimeInterval = 0.05

    private struct Hosted {
        let shot: BranchSnapshotWindow
        let terminal: TerminalStandIn
        let session: FakeTerminalSession
        let tab: TerminalTab
    }

    /// The window with three tabs; the first, selected, shows the offer, its terminal view the first responder.
    private func hosted() async throws -> Hosted {
        let terminal = TerminalStandIn()
        let sessions = SnapshotSessions.threeTabTitles.enumerated().map { index, title in
            FakeTerminalSession(title: title, view: index == 0 ? terminal : NSView())
        }
        var options = BranchSnapshotWindow.Options()
        options.sessions = sessions
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        await SnapshotSessions.openTabs(sessions.count, in: shot.workspace.terminal)
        let tab = try #require(shot.workspace.terminal.tabs.first)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(shot.window.makeFirstResponder(terminal))
        tab.resumeOffer = TerminalAgentResume(kind: .claude, sessionID: Self.id)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        LayoutElementCollector.enableAccessibility()
        shot.window.layoutIfNeeded()
        return Hosted(shot: shot, terminal: terminal, session: sessions[0], tab: tab)
    }

    @Test func showingTheOfferLeavesTheKeyboardInTheTerminal() async throws {
        let hosted = try await hosted()
        let resume = try #require(await centre(of: "Resume", in: hosted.shot.window), "the offer shows")
        #expect(hosted.shot.window.firstResponder === hosted.terminal)
        #expect(resume.y < hosted.terminal.convert(hosted.terminal.bounds, to: nil).minY, "under the terminal")
        await hosted.shot.close()
    }

    @Test func oneClickOnResumeTypesTheLineAndKeepsTheFocus() async throws {
        let hosted = try await hosted()
        let resume = try #require(await centre(of: "Resume", in: hosted.shot.window))
        try await click(at: resume, in: hosted.shot.window)
        let line = "claude --resume \(Self.id)"
        #expect(await Poll.until { hosted.session.typedLines == [line] }, "\(hosted.session.typedLines)")
        #expect(await Poll.until { hosted.tab.resumeOffer == nil }, "the offer goes")
        #expect(hosted.shot.window.firstResponder === hosted.terminal)
        await hosted.shot.close()
    }

    @Test func oneClickOnTheCrossHidesTheOfferAndKeepsTheFocus() async throws {
        let hosted = try await hosted()
        let dismiss = try #require(await centre(of: "Dismiss", in: hosted.shot.window))
        try await click(at: dismiss, in: hosted.shot.window)
        #expect(await Poll.until { hosted.tab.resumeOffer == nil })
        #expect(hosted.session.typedLines == [])
        #expect(hosted.shot.window.firstResponder === hosted.terminal)
        await hosted.shot.close()
    }

    @Test func theOfferStringsHaveEnglishAndVietnamese() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let keys = [
            "terminal.resume.message.claude", "terminal.resume.message.codex", "terminal.resume.button",
            "terminal.resume.dismiss", "terminal.resume.hint.session", "terminal.resume.hint.picker",
            "terminal.resume.shellBusy", "terminal.menu.resumeAISession",
        ]
        for key in keys {
            let en = english.localizedString(forKey: key, value: nil, table: "Terminal")
            let vi = vietnamese.localizedString(forKey: key, value: nil, table: "Terminal")
            #expect(en != key, "\(key) en")
            #expect(vi != key, "\(key) vi")
            #expect(en != vi, "\(key)")
        }
        #expect(AISessionNotice.shellBusy.text(bundle: english).hasPrefix("Resume types its command"))
    }

    // MARK: Helpers

    /// The window point at the centre of the first SwiftUI element labelled `label`, once the tree has it.
    private func centre(of label: String, in window: NSWindow) async -> NSPoint? {
        var found: NSObject?
        _ = await Poll.until {
            var visited: Set<ObjectIdentifier> = []
            found = window.contentView.flatMap { Self.find(label, in: $0, visited: &visited) }
            return found != nil
        }
        guard let found else {
            return nil
        }
        let frame = AccessibilityNodeInfo(node: found).screenFrame
        return window.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
    }

    /// A depth-first walk of views (subviews and accessibility children) and SwiftUI elements (their children).
    private static func find(_ label: String, in object: NSObject, visited: inout Set<ObjectIdentifier>) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return nil
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if info.label == label, info.screenFrame.width > 0 {
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(label, in: child, visited: &visited) {
                return hit
            }
        }
        return nil
    }

    /// One click at window point `point`: its mouse-up queued first (it ends the tracking loop the mouse-down
    /// starts), then the mouse-down through `NSApp.sendEvent`; then a settle.
    private func click(at point: NSPoint, in window: NSWindow) async throws {
        let pressed = ProcessInfo.processInfo.systemUptime
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: type == .leftMouseUp ? pressed + Self.pressDuration : pressed,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                NSApp.sendEvent(event)
            }
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }
}
