import AppKit
import Foundation
@testable import TerminalKit
import Testing

/// OSC 52 fed into a real session view never changes the system pasteboard. If it ever did, the user's previous
/// pasteboard items are put back before the test ends.
@MainActor
struct TerminalPasteboardTests {
    private static let escape: UInt8 = 0x1B
    private static let bell: UInt8 = 0x07

    /// Every item of the pasteboard as (type, data) pairs, enough to restore it.
    private typealias Snapshot = [[(NSPasteboard.PasteboardType, Data)]]

    private func osc(_ body: String) -> [UInt8] {
        [Self.escape, UInt8(ascii: "]")] + Array(body.utf8) + [Self.bell]
    }

    private func snapshot(_ pasteboard: NSPasteboard) -> Snapshot {
        (pasteboard.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        }
    }

    private func restore(_ items: Snapshot, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let restored = items.map { pairs in
            let item = NSPasteboardItem()
            for (type, data) in pairs {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(restored)
    }

    @Test func oscFiftyTwoLeavesTheSystemPasteboardUnchanged() throws {
        let pasteboard = NSPasteboard.general
        let changeCount = pasteboard.changeCount
        let saved = snapshot(pasteboard)
        let savedStrings = pasteboard.pasteboardItems?.map { $0.string(forType: .string) }
        defer {
            if pasteboard.changeCount != changeCount {
                restore(saved, to: pasteboard)
            }
        }
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        // The real view stays the proxy's forwarding target: its own `clipboardCopy` would write the pasteboard.
        let session = TerminalTestSupport.makeSession(configuration)
        let payload = Data("kite-osc52-should-never-land".utf8).base64EncodedString()
        let stream = osc("52;c;" + payload) + osc("52;;" + payload) + osc("52;c;?") + osc("2;after-osc52")
        session.terminalView.feed(byteArray: stream[...])
        #expect(session.title == "after-osc52") // Positive control: the parser got past the OSC 52 sequences.
        #expect(pasteboard.changeCount == changeCount)
        #expect(pasteboard.pasteboardItems?.map { $0.string(forType: .string) } == savedStrings)
    }
}
