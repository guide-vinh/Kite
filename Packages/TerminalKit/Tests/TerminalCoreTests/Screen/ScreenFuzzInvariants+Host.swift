@testable import TerminalCore

/// T7 round B fuzz invariants (brief item 6): the link table stays within its cap and every cell's `linkID` resolves
/// (or is 0); the title and every stacked title are within the cap, free of removed scalars and trimmed; the stack is
/// within its depth; under the default `.deny` policy no clipboard write ever reaches the host.
extension ScreenFuzzInvariants {
    /// Takes the host changes of `emulator` and checks them and the host state.
    static func hostViolation(in emulator: inout TerminalEmulator) -> String? {
        if let write = emulator.takeHostChanges().clipboardWrite {
            return "clipboard write of \(write.utf8.count) bytes under .deny"
        }
        let screen = emulator.screen
        if screen.hyperlinks.count > screen.hyperlinks.maxCount {
            return "link table holds \(screen.hyperlinks.count) > \(screen.hyperlinks.maxCount)"
        }
        for grid in [screen.grid, screen.inactiveGrid] {
            for row in grid {
                for cell in row.cells where cell.linkID != TerminalCell.noLinkID {
                    if screen.hyperlink(for: cell.linkID) == nil {
                        return "cell link id \(cell.linkID) does not resolve"
                    }
                }
            }
        }
        if screen.titleStack.count > TerminalLimits.maxTitleStackDepth {
            return "title stack depth \(screen.titleStack.count)"
        }
        for title in [screen.title] + screen.titleStack {
            if let violation = titleViolation(title) {
                return violation
            }
        }
        return nil
    }

    private static func titleViolation(_ title: String) -> String? {
        if title.count > TerminalLimits.maxTitleLength {
            return "title of \(title.count) characters"
        }
        if title.unicodeScalars.contains(where: OSCTitleSanitizer.isRemoved) {
            return "title holds a removed scalar"
        }
        if title.hasPrefix(" ") || title.hasSuffix(" ") || title.contains("  ") {
            return "title not collapsed and trimmed"
        }
        return nil
    }
}
