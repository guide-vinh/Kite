import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The branch button's plate, placement and keys.
@MainActor
struct BranchButtonPresentationTests {
    @Test func aPlateForEveryState() {
        #expect(BranchButtonPlateState.rest.fill == nil)
        #expect(BranchButtonPlateState.hover.fill == .hoverFill)
        #expect(BranchButtonPlateState.pressed.fill == .pressedFill)
        #expect(BranchButtonPlateState.open.fill == .chipFill)
        #expect(BranchButtonPlateState.focused.fill == .hoverFill)
    }

    @Test func onlyTheOpenChipIsRaisedAndOnlyFocusHasARing() {
        for state in BranchButtonPlateState.allCases {
            #expect(state.castsShadow == (state == .open), "\(state)")
            #expect(state.showsFocusRing == (state == .focused), "\(state)")
            #expect((state.edge(theme: .kiteSky) != nil) == (state == .open), "\(state)")
        }
        #expect(BranchButtonPlateState.open.edge(theme: .kiteSky) == .chipHighlight)
        #expect(BranchButtonPlateState.open.edge(theme: .highContrast) == .separator)
    }

    @Test func pressedBeatsOpenBeatsFocusBeatsHover() {
        typealias State = BranchButtonPlateState
        #expect(State.resolve(isOpen: true, isPressed: true, isFocused: true, isHovered: true) == .pressed)
        #expect(State.resolve(isOpen: true, isPressed: false, isFocused: true, isHovered: true) == .open)
        #expect(State.resolve(isOpen: false, isPressed: false, isFocused: true, isHovered: true) == .focused)
        #expect(State.resolve(isOpen: false, isPressed: false, isFocused: false, isHovered: true) == .hover)
        #expect(State.resolve(isOpen: false, isPressed: false, isFocused: false, isHovered: false) == .rest)
    }

    @Test func anInactiveWindowDimsTheButton() {
        #expect(InactiveWindowDimming.branchButton.opacity(in: .inactive) == 0.6)
        #expect(InactiveWindowDimming.branchButton.opacity(in: .key) == 1)
    }

    @Test func reduceMotionMakesThePlateInstant() {
        #expect(Motion.branchButtonHover(isHovering: true, reduceMotion: true) == nil)
        #expect(Motion.branchButtonHover(isHovering: true, reduceMotion: false) != nil)
    }

    private func geometry(window: CGSize) -> BranchPopupGeometry {
        BranchPopupGeometry(
            window: window, windowMargin: 80, edgeMargin: 8, buttonGap: 8, fallbackOrigin: CGPoint(x: 70, y: 96)
        )
    }

    @Test func theCardSitsUnderTheButton() {
        let button = CGRect(x: 64, y: 66, width: 170, height: 22)
        let placement = geometry(window: CGSize(width: 1440, height: 900))
            .placement(button: button, preferredWidth: 560)
        #expect(placement.origin == CGPoint(x: 64, y: 96))
        #expect(placement.width == 560)
        #expect(placement.maxHeight == CGFloat(788), "PopupGeometry.room: its bottom margin, not the side margin")
    }

    @Test func aHiddenSidebarUsesTheWindowsLeadingInsetAtTheSameHeight() {
        let placement = geometry(window: CGSize(width: 1440, height: 900)).placement(button: nil, preferredWidth: 560)
        #expect(placement.origin == CGPoint(x: 70, y: 96))
    }

    @Test func aNarrowWindowNarrowsTheCardAndKeepsItIn() {
        let button = CGRect(x: 300, y: 66, width: 100, height: 22)
        let placement = geometry(window: CGSize(width: 640, height: 420))
            .placement(button: button, preferredWidth: 560)
        #expect(placement.width == CGFloat(480))
        #expect(placement.origin.x == 640 - placement.width - 8)
    }

    @Test func theCutoutLeavesTheWindowButTheButton() {
        let window = CGRect(x: 0, y: 0, width: 400, height: 300)
        let button = CGRect(x: 40, y: 50, width: 120, height: 22)
        let path = ScrimCutoutShape(cutout: button, cornerRadius: 6).path(in: window)
        #expect(path.contains(CGPoint(x: 10, y: 10), eoFill: true), "the scrim")
        #expect(!path.contains(CGPoint(x: 100, y: 60), eoFill: true), "the button")
    }

    /// ⌘↩ is no field editor command: the field takes it as a key equivalent, with ⌘ alone.
    @Test func theFieldTakesCommandReturnOnly() throws {
        let field = FocusOnAppearTextField(string: "")
        var count = 0
        field.onCommandReturn = {
            count += 1
            return true
        }
        func event(_ modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
            try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
                characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36
            ))
        }
        #expect(try field.performKeyEquivalent(with: event(.command)))
        #expect(count == 1)
        #expect(try !field.performKeyEquivalent(with: event([.command, .shift])))
        #expect(try !field.performKeyEquivalent(with: event([])))
        #expect(count == 1)
    }

    @Test func theProbeIgnoresClicksAndMeasuresFromTheWindowTop() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [],
            backing: .buffered,
            defer: true
        )
        let probe = WindowFrameProbeView(frame: NSRect(x: 20, y: 250, width: 100, height: 22))
        window.contentView?.addSubview(probe)
        #expect(probe.hitTest(NSPoint(x: 30, y: 255)) == nil)
        let frame = try #require(probe.frameFromWindowTop)
        #expect(frame == CGRect(x: 20, y: 28, width: 100, height: 22))
    }
}
