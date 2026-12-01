import AppKit
import TerminalCore

/// Pure decisions of the view's mouse handling (brief T11 B, TE-IN-07/08/09, ADR 0031 D7).
enum TerminalMouseRouter {
    /// True when mouse events go to the program: it asked for mouse tracking, Shift is not held (Shift always
    /// selects) and the live screen is shown (a scrolled-up view selects instead).
    static func reports(modes: TerminalModes, shiftHeld: Bool, isAtBottom: Bool) -> Bool {
        modes.mouseTracking != .off && !shiftHeld && isAtBottom
    }

    /// True when a button press goes to the program: `reports`, with Option bypassing tracking as Shift does
    /// (iTerm2's rule, brief KE-A as SEL1), so an Option-drag selects over Claude Code's fullscreen renderer.
    static func reportsPress(modes: TerminalModes, flags: NSEvent.ModifierFlags, isAtBottom: Bool) -> Bool {
        let bypass = flags.contains(.shift) || flags.contains(.option)
        return reports(modes: modes, shiftHeld: bypass, isAtBottom: isAtBottom)
    }

    /// True for a press that may open an image path on its release (IMAGECLICK): click count 1 and no ⌘, ⇧, ⌥ or ⌃.
    static func isPlainClick(clickCount: Int, flags: NSEvent.ModifierFlags) -> Bool {
        clickCount == 1 && flags.intersection([.command, .shift, .option, .control]).isEmpty
    }

    /// True when a press starts a rectangular selection: Option held and the program does not track the mouse. With
    /// tracking on the Option is the bypass, so the selection is linear [design choice, brief KE-A].
    static func selectsRectangle(flags: NSEvent.ModifierFlags, modes: TerminalModes) -> Bool {
        flags.contains(.option) && modes.mouseTracking == .off
    }

    /// Where a wheel event goes: reports when reporting is active (same rule as clicks, so Shift-scroll moves the
    /// scrollback even while a program tracks the mouse [design choice]), else arrow keys under alternate scroll,
    /// else the viewport on the normal screen, else nowhere.
    static func wheelRoute(
        modes: TerminalModes, isAlternateScreen: Bool, shiftHeld: Bool, isAtBottom: Bool
    ) -> TerminalWheelRoute {
        if reports(modes: modes, shiftHeld: shiftHeld, isAtBottom: isAtBottom) {
            return .report
        }
        if AlternateScroll.isActive(modes: modes, isAlternateScreen: isAlternateScreen) {
            return .alternateScroll
        }
        return isAlternateScreen ? .none : .viewport
    }

    /// The selection granularity of a click: 1 = character, 2 = word, 3 or more = line.
    static func granularity(clickCount: Int) -> TerminalSelectionGranularity {
        if clickCount >= TerminalMouseConstants.lineClickCount {
            return .line
        }
        return clickCount == TerminalMouseConstants.wordClickCount ? .word : .character
    }

    /// Lines one auto-scroll tick moves when the pointer is `distance` points past the view's edge: 1, plus one per
    /// cell height, at most `TerminalMouseConstants.maxAutoScrollLinesPerTick`.
    static func autoScrollLines(distance: CGFloat, cellHeight: CGFloat) -> Int {
        guard cellHeight > 0, distance > 0 else {
            return 1
        }
        let extra = Int((distance / cellHeight).rounded(.down))
        return min(1 + extra, TerminalMouseConstants.maxAutoScrollLinesPerTick)
    }

    /// The report modifiers of `flags`: Shift, either Option as Meta, Control (⌘ is never reported).
    static func modifiers(from flags: NSEvent.ModifierFlags) -> MouseModifiers {
        var modifiers: MouseModifiers = []
        if flags.contains(.shift) {
            modifiers.insert(.shift)
        }
        if flags.contains(.option) {
            modifiers.insert(.meta)
        }
        if flags.contains(.control) {
            modifiers.insert(.control)
        }
        return modifiers
    }

    /// The reported button of an "other" mouse button, or nil for buttons past the middle one.
    static func otherButton(number: Int) -> MouseButton? {
        number == TerminalMouseConstants.middleButtonNumber ? .middle : nil
    }
}
