import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The terminal context menu on both engines (brief 49 Peer 4, FR-TERM-23): Copy, Copy Clean (step 50 A11), Paste,
/// then the two output items, each aimed at the clicked view; the output items are enabled only with a finished
/// command's output, and Copy Output puts exactly that text on the view's pasteboard.
@MainActor
struct TerminalContextMenuTests {
    private static func rightClick() throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .rightMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }

    private static func stream(nonce: String) -> [UInt8] {
        ShellIntegrationStream.bytes(
            ShellIntegrationStream.promptStart
                + ShellIntegrationStream.command("ls", nonce: nonce, output: ["a.txt", "b.txt"], exit: 0)
                + ShellIntegrationStream.promptStart + "% "
        )
    }

    private static func expectItems(of menu: NSMenu, target: NSView) {
        #expect(menu.items.map(\.action) == [
            #selector(NSText.copy(_:)), TerminalContextMenuAction.copyClean, #selector(NSText.paste(_:)), nil,
            TerminalContextMenuAction.selectLastOutput, TerminalContextMenuAction.copyLastOutput,
        ])
        #expect(menu.items.filter { !$0.isSeparatorItem }.allSatisfy { $0.target === target })
        #expect(menu.items[4].title == TerminalBlockStrings.selectLastOutput)
        #expect(menu.items[5].title == TerminalBlockStrings.copyLastOutput)
    }

    @Test func kiteViewMenuOffersTheOutputItemsOnceACommandFinished() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.contextMenu.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let session = try KiteSessionTestSupport.makeSession(
            ShellIntegrationStream.configuration(in: directory), pasteboard: pasteboard
        )
        let view = session.gridView
        let menu = try #require(view.menu(for: Self.rightClick()))
        Self.expectItems(of: menu, target: view)
        #expect(!view.validateUserInterfaceItem(menu.items[4]), "no command yet")
        try session.engine.feed(Self.stream(nonce: #require(session.environment["KITE_SHELL_INTEGRATION_NONCE"])))
        #expect(view.validateUserInterfaceItem(menu.items[4]))
        #expect(view.validateUserInterfaceItem(menu.items[5]))
        view.copyLastCommandOutput(nil)
        #expect(pasteboard.string(forType: .string) == "a.txt\nb.txt")
    }

    @Test func swiftTermViewMenuOffersTheOutputItemsOnceACommandFinished() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        let view = try #require(session.kiteView)
        let menu = try #require(view.menu(for: Self.rightClick()))
        Self.expectItems(of: menu, target: view)
        #expect(!view.validateUserInterfaceItem(menu.items[4]), "no command yet")
        let nonce = try #require(session.environment.first { $0.hasPrefix("KITE_SHELL_INTEGRATION_NONCE=") })
            .split(separator: "=", maxSplits: 1).last.map(String.init) ?? ""
        view.feed(byteArray: Self.stream(nonce: nonce)[...])
        session.handlePendingShellMarks()
        #expect(view.validateUserInterfaceItem(menu.items[4]))
        #expect(session.lastCommandOutput() == "a.txt\nb.txt")
    }

    /// Fix round 2, N9: SwiftTerm validates with the prompt log's cheap check (no buffer walk), which agrees with the
    /// output: a last command without output leaves the items disabled, a later one with output enables them.
    @Test func swiftTermValidationFollowsTheLastFinishedCommand() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(ShellIntegrationStream.configuration(in: directory))
        session.terminalView.setFrameSize(NSSize(width: 900, height: 420))
        let view = try #require(session.kiteView)
        let item = try #require(view.menu(for: Self.rightClick())?.items[5])
        let nonce = try #require(session.environment.first { $0.hasPrefix("KITE_SHELL_INTEGRATION_NONCE=") })
            .split(separator: "=", maxSplits: 1).last.map(String.init) ?? ""
        let feed = { (stream: String) in
            view.feed(byteArray: ShellIntegrationStream.bytes(stream)[...])
            session.handlePendingShellMarks()
        }
        let silent = ShellIntegrationStream.command("true", nonce: nonce, output: [], exit: 0)
        feed(ShellIntegrationStream.promptStart + silent + ShellIntegrationStream.promptStart + "% ")
        #expect(!view.validateUserInterfaceItem(item), "no output lines")
        #expect((session.lastCommandOutput() ?? "").isEmpty)
        feed(ShellIntegrationStream.command("ls", nonce: nonce, output: ["a.txt"], exit: 0)
            + ShellIntegrationStream.promptStart + "% ")
        #expect(view.validateUserInterfaceItem(item))
        #expect(session.lastCommandOutput() == "a.txt")
    }
}
