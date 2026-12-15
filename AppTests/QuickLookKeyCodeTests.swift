import AppKit
import CoreKit
@testable import Kite
import Testing

/// TREEQL: the keys the Quick Look panel hands to the tree it follows, by key code.
struct QuickLookKeyCodeTests {
    @Test func spaceAndTheVerticalArrowsGoToTheFollower() {
        #expect(QuickLookKeyCode.key(keyCode: QuickLookKeyCode.space, modifiers: []) == .toggle)
        #expect(QuickLookKeyCode.key(keyCode: QuickLookKeyCode.downArrow, modifiers: [.numericPad, .function]) == .next)
        #expect(QuickLookKeyCode
            .key(keyCode: QuickLookKeyCode.upArrow, modifiers: [.numericPad, .function]) == .previous)
    }

    @Test func otherKeysAndModifiedKeysStayThePanels() {
        let leftArrow: UInt16 = 123
        let escape: UInt16 = 53
        #expect(QuickLookKeyCode.key(keyCode: leftArrow, modifiers: []) == nil)
        #expect(QuickLookKeyCode.key(keyCode: escape, modifiers: []) == nil)
        #expect(QuickLookKeyCode.key(keyCode: QuickLookKeyCode.downArrow, modifiers: [.command]) == nil)
        #expect(QuickLookKeyCode.key(keyCode: QuickLookKeyCode.space, modifiers: [.option]) == nil)
    }
}
