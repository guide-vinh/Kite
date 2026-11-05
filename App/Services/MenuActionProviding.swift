/// Search Everywhere's source of actions: the main menu's items as values (`MenuActionEntry`) and a way to run one.
/// The app reads the real main menu (`MainMenuActionProvider`); tests pass a fake.
@MainActor
protocol MenuActionProviding: AnyObject {
    /// Every listed action, in menu order, with its current key equivalent and enabled state.
    func actions() -> [MenuActionEntry]
    /// Runs the item at `entry.path` as the menu would (on the key window); `false` when it is gone or disabled.
    @discardableResult
    func perform(_ entry: MenuActionEntry) -> Bool
}
