import SwiftUI

/// A project quick switcher row as one VoiceOver element (project switcher spec §7): a button, except a missing folder,
/// which only offers "Remove from Recent Projects".
private struct ProjectSwitcherRowAccessibility: ViewModifier {
    let row: ProjectSwitcherRow
    let isSelected: Bool
    let remove: () -> Void
    @Environment(\.keymap) private var keymap
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        let shortcut = row.shortcutSlot
            .flatMap(ShortcutAction.goToProject(slot:))
            .flatMap { keymap.shortcut(for: $0) }?
            .displayText()
        let bundle = LocalizedBundle.bundle(for: locale)
        let element = content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: ProjectSwitcherAccessibility.label(
                for: row,
                bundle: bundle,
                locale: locale
            )))
            .accessibilityValue(Text(verbatim: ProjectSwitcherAccessibility.value(
                for: row, shortcut: shortcut, bundle: bundle, locale: locale
            )))
            .accessibilityHint(Text(verbatim: ProjectSwitcherAccessibility.hint(
                for: row,
                bundle: bundle,
                locale: locale
            )))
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
