import CoreGraphics
@testable import Kite
import Testing

/// Step 51: the menu bar list's scroll cue. A list that fits fades nowhere; a longer one fades its bottom at the top,
/// both edges in the middle, its top at the end.
struct MenuBarScrollCueTests {
    @Test func aListThatFitsDoesNotFade() {
        let cue = MenuBarScrollCue(offset: 0, contentHeight: 200, viewportHeight: 200)
        #expect(!cue.fadesTop)
        #expect(!cue.fadesBottom)
    }

    @Test func atTheTopOnlyTheBottomFades() {
        let cue = MenuBarScrollCue(offset: 0, contentHeight: 500, viewportHeight: 360)
        #expect(!cue.fadesTop)
        #expect(cue.fadesBottom)
    }

    @Test func inTheMiddleBothFade() {
        let cue = MenuBarScrollCue(offset: 70, contentHeight: 500, viewportHeight: 360)
        #expect(cue.fadesTop)
        #expect(cue.fadesBottom)
    }

    @Test func atTheEndOnlyTheTopFades() {
        let cue = MenuBarScrollCue(offset: 140, contentHeight: 500, viewportHeight: 360)
        #expect(cue.fadesTop)
        #expect(!cue.fadesBottom)
        let nearlyEnd = MenuBarScrollCue(offset: 139.75, contentHeight: 500, viewportHeight: 360)
        #expect(!nearlyEnd.fadesBottom, "within the tolerance counts as the end")
    }

    @Test func aBounceAboveTheTopDoesNotFadeTheTop() {
        let cue = MenuBarScrollCue(offset: -12, contentHeight: 500, viewportHeight: 360)
        #expect(!cue.fadesTop)
    }
}
