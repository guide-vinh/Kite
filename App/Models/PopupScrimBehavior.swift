/// How a popup card's scrim (`QuickOpenScrimView`) treats clicks: what a click outside the card does
/// (`PopupOutsideClick`) and whether the card is still presented (`isActive`). `isActive` reads the view model's live
/// state, so the scrim goes inert the moment the card is dismissed, also by Esc or Return, while it is still fading out
/// (UX1-06): a SwiftUI view that is being removed gets no more updates. Set per card by `ProjectWindowContent`
/// (`\.popupScrimBehavior`); the default is modal and always active.
struct PopupScrimBehavior: Sendable {
    var outsideClick: PopupOutsideClick = .closes
    var isActive: @MainActor @Sendable () -> Bool = { true }

    /// A centred, dimmed card: an outside click only closes it.
    static func modal(isActive: @escaping @MainActor @Sendable () -> Bool) -> Self {
        PopupScrimBehavior(outsideClick: .closes, isActive: isActive)
    }

    /// An anchored card: an outside click closes it and reaches the view under it.
    static func passesThrough(isActive: @escaping @MainActor @Sendable () -> Bool) -> Self {
        PopupScrimBehavior(outsideClick: .closesAndPassesThrough, isActive: isActive)
    }
}
