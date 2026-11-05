/// The "Go to Project N" actions by rail slot (`ProjectShortcutSlot`).
extension ShortcutAction {
    /// The actions for ⌥⌘1…9, in slot order.
    static let goToProjectActions: [ShortcutAction] = [
        .goToProject1, .goToProject2, .goToProject3, .goToProject4, .goToProject5,
        .goToProject6, .goToProject7, .goToProject8, .goToProject9,
    ]

    /// The action of slot `slot` (1…9); `nil` outside.
    static func goToProject(slot: Int) -> ShortcutAction? {
        let index = slot - 1
        return goToProjectActions.indices.contains(index) ? goToProjectActions[index] : nil
    }
}
