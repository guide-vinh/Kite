#if DEBUG
    import AppKit
    import Foundation
    @testable import Kite
    import Testing

    /// FIXBASICS8 (f03 F23): Copy Path writes the pasteboard it is given, so the live-check copy's tree writes the
    /// named pasteboard its editor pastes from, and never the person's clipboard. Never touches the general pasteboard.
    @MainActor
    struct GeneralPasteboardWriterTests {
        @Test func aNamedWriterWritesThatPasteboard() {
            let name = "kite.test.pathCopy.\(UUID().uuidString)"
            let pasteboard = NSPasteboard(name: NSPasteboard.Name(name))
            defer { pasteboard.releaseGlobally() }
            GeneralPasteboardWriter(name: name).write("my docs/a b.txt")
            #expect(pasteboard.string(forType: .string) == "my docs/a b.txt")
        }

        @Test func theCopysTreeAndEditorShareOnePasteboard() {
            let copyName = LiveCheckHookPolicy.clipboardName(bundleID: "com.kite.app.agentcheck")
            #expect(copyName != nil)
            #expect(GeneralPasteboardWriter(name: copyName).name == copyName)
            #expect(GeneralPasteboardWriter().name == nil) // Kite itself: the general pasteboard.
        }
    }
#endif
