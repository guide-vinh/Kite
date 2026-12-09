import AppKit

/// Which double clicks count as a double click on a window's empty title band (TITLEZOOM). Pure: the monitor
/// (`TitlebarDoubleClickMonitor`) passes it the window's numbers and the accessibility roles under the pointer.
///
/// The band is the title bar's height (the window's content runs under it, `fullSizeContentView`) and, in a window
/// with a toolbar (the project windows), the panel gutter too: there the top row of the floating panels starts one
/// gutter down (`Layout.panelGutter`), so its empty space reaches below the title bar.
enum TitlebarDoubleClickTarget {
    /// The roles of elements that keep their own clicks: buttons, tabs, pills, fields and other controls. A point whose
    /// element, or one of that element's ancestors, has one of these roles is not empty. Containers (a tab group, a
    /// scroll area) are not in it: the empty space beside the tabs belongs to them and is part of the band.
    static let controlRoles: Set<NSAccessibility.Role> = [
        .button, .radioButton, .checkBox, .popUpButton, .menuButton, .textField, .textArea, .comboBox, .slider,
        .link, .incrementor, .disclosureTriangle, .scrollBar, .colorWell, .splitter,
    ]
    /// How many ancestors of the element under the pointer are checked for a control role.
    static let ancestorLimit = 12

    /// The band's height in points, from the window's top edge.
    static func bandHeight(titlebarHeight: CGFloat, hasToolbar: Bool) -> CGFloat {
        titlebarHeight + (hasToolbar ? Layout.panelGutter : 0)
    }

    /// Whether a point `distanceFromTop` points below the window's top edge lies in the band.
    static func isInBand(distanceFromTop: CGFloat, bandHeight: CGFloat) -> Bool {
        distanceFromTop >= 0 && distanceFromTop < bandHeight
    }

    /// Whether a click is a plain double click (a held modifier key keeps the click's own meaning).
    static func isPlainDoubleClick(clickCount: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
        clickCount == 2 && modifiers.intersection([.command, .control, .option, .shift]).isEmpty
    }

    /// Whether the roles under the pointer (the element first, then its ancestors) leave the point empty.
    static func isEmpty(roles: [NSAccessibility.Role]) -> Bool {
        !roles.prefix(ancestorLimit + 1).contains(where: controlRoles.contains)
    }
}
