import SwiftUI

/// A project quick switcher row as one VoiceOver element (project switcher spec §7): a button, except a missing folder,
/// which only offers "Remove from Recent Projects".
private struct ProjectSwitcherRowAccessibility: ViewModifier {
    let row: ProjectSwitcherRow
    let isSelected: Bool
    let remove: () -> Void
    @Environment(\.keymap) private var keymap

    func body(content: Content) -> some View {
        let shortcut = row.shortcutSlot
            .flatMap(ShortcutAction.goToProject(slot:))
            .flatMap { keymap.shortcut(for: $0) }?
            .displayText()
        let element = content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: ProjectSwitcherAccessibility.label(for: row)))
            .accessibilityValue(Text(verbatim: ProjectSwitcherAccessibility.value(for: row, shortcut: shortcut)))
            .accessibilityHint(Text(verbatim: ProjectSwitcherAccessibility.hint(for: row)))
            .accessibilityAddTraits(traits)
        if row.kind == .missing {
            element.accessibilityAction(named: Text("recents.remove"), remove)
        } else {
            element
        }
    }

    private var traits: AccessibilityTraits {
        let base: AccessibilityTraits = row.kind == .missing ? [] : .isButton
        return isSelected ? base.union(.isSelected) : base
    }
}

extension View {
    func projectSwitcherRowAccessibility(
        _ row: ProjectSwitcherRow,
        isSelected: Bool,
        remove: @escaping () -> Void
    ) -> some View {
        modifier(ProjectSwitcherRowAccessibility(row: row, isSelected: isSelected, remove: remove))
    }
}
