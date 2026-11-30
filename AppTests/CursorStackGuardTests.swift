import AppKit
@testable import Kite
import Testing

/// UX1-13: no view pushes or pops the cursor stack, so a missing or an extra hover exit cannot leave a cursor pushed or
/// pop another view's cursor. The branch button's hand comes from a cursor rect, which the window resets itself.
/// The source check (no `NSCursor.pop`, no `.push()` under App/) is `make test-app-sources`
/// (scripts/check-app-sources.py): the test host never reads the checkout (ADR 2026-11-30 test-host-outside-documents).
@MainActor
struct CursorStackGuardTests {
    @Test func theHandCoversTheWholeButtonAndTakesNoClick() {
        let view = PointingHandCursorView(frame: NSRect(x: 4, y: 4, width: 120, height: 22))
        #expect(view.cursorRect == view.bounds)
        #expect(view.hitTest(NSPoint(x: 10, y: 10)) == nil)
    }
}
