import AppKit
@testable import EditorKit
import Testing

/// IDLEWIN: with `EditorConfiguration.pasteboardName` set, Copy, Cut and Paste (one selection) use that named
/// pasteboard only; the general pasteboard is neither read nor written (its change count stays).
@MainActor
struct EditorClipboardTests {
    static let text = "alpha\nbeta\n"

    private func harness() -> (EditorHarness, NSPasteboard) {
        let name = "kite-test-clipboard-\(UUID().uuidString)"
        var configuration = TestPalette.configuration()
        configuration.pasteboardName = name
        return (EditorHarness(text: Self.text, configuration: configuration), NSPasteboard(name: .init(name)))
    }

    @Test func copyAndPasteStayOnTheNamedPasteboard() {
        let (harness, pasteboard) = harness()
        defer {
            harness.close()
            pasteboard.releaseGlobally()
        }
        let general = NSPasteboard.general.changeCount
        #expect(harness.textView.caretPasteboard.name == pasteboard.name)
        harness.textView.setSelectedRange(NSRange(location: 0, length: 5))
        harness.textView.copy(nil)
        #expect(pasteboard.string(forType: .string) == "alpha")
        harness.textView.setSelectedRange(NSRange(location: (Self.text as NSString).length, length: 0))
        harness.textView.paste(nil)
        harness.finishEvent()
        #expect(harness.buffer.text == Self.text + "alpha")
        #expect(NSPasteboard.general.changeCount == general)
    }

    @Test func cutStaysOnTheNamedPasteboardAndIsOneUndoStep() {
        let (harness, pasteboard) = harness()
        defer {
            harness.close()
            pasteboard.releaseGlobally()
        }
        let general = NSPasteboard.general.changeCount
        harness.textView.setSelectedRange(NSRange(location: 6, length: 4))
        harness.textView.cut(nil)
        harness.finishEvent()
        #expect(pasteboard.string(forType: .string) == "beta")
        #expect(harness.buffer.text == "alpha\n\n")
        harness.buffer.undoManager.undo()
        #expect(harness.buffer.text == Self.text)
        #expect(NSPasteboard.general.changeCount == general)
    }

    @Test func withoutANameTheGeneralPasteboardIsUsed() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        #expect(harness.textView.caretPasteboard.name == NSPasteboard.general.name)
    }
}
