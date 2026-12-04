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

}
