import SwiftUI

/// The project quick switcher's footer (project switcher spec §5): the order is fixed, so only the ↩ label and the ⌘⌫
/// hint change with the selection.
extension PopupFooterHint {
    /// Return switches to the selected open project.
    static var switchProject: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.return.character, modifiers: [])],
            title: Text("projectSwitcher.footer.switch")
        )
    }

    /// ⌘⌫ drops the selected recent project from the list.
    static var removeRecent: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])],
            title: Text("projectSwitcher.footer.remove")
        )
    }

    /// The hints for the selected `row` (`nil`: "No matches"); ⌘⌫ removes only with an empty field. Esc is the field
    /// row's cap, not a hint (spec §5).
    static func projectSwitcherFooter(for row: ProjectSwitcherRow?, isQueryEmpty: Bool) -> [PopupFooterHint] {
        let removes = isQueryEmpty && row?.isRemovable == true
        var hints: [PopupFooterHint] = [.navigate]
        switch row?.kind {
        case .open:
            hints.append(.switchProject)
        case .recent:
            hints.append(.open)
        case .current, .missing, nil:
            break
        }
        if removes {
            hints.append(.removeRecent)
        }
        return hints
    }
}
