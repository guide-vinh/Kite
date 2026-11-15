import AppKit
import Foundation
@testable import Kite
import Testing

/// UX1-13: no view pushes or pops the cursor stack, so a missing or an extra hover exit cannot leave a cursor pushed or
/// pop another view's cursor. The branch button's hand comes from a cursor rect, which the window resets itself.
@MainActor
struct CursorStackGuardTests {
    /// `App/` next to this test's own folder.
    private static var appSources: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "App", directoryHint: .isDirectory)
    }

    @Test func theAppNeverPushesOrPopsTheCursor() throws {
        let files = FileManager.default.enumerator(at: Self.appSources, includingPropertiesForKeys: nil)
        let sources = try #require(files?.allObjects as? [URL]).filter { $0.pathExtension == "swift" }
        #expect(sources.count > 100, "the guard must really read the sources")
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("NSCursor.pop"), "\(file.lastPathComponent)")
            #expect(!text.contains(".push()"), "\(file.lastPathComponent)")
        }
    }

    @Test func theHandCoversTheWholeButtonAndTakesNoClick() {
        let view = PointingHandCursorView(frame: NSRect(x: 4, y: 4, width: 120, height: 22))
        #expect(view.cursorRect == view.bounds)
        #expect(view.hitTest(NSPoint(x: 10, y: 10)) == nil)
    }
}
