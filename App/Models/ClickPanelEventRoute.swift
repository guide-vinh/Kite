/// What an event does to a click-opened card in a non-activating panel (`ClickPanelPresenter`, UX1-11): the card never
/// takes the keyboard or a click meant for something else.
enum ClickPanelEventRoute: Sendable, Equatable {
    /// The event goes on and the card stays: a click on the card itself, or on its button (whose own action toggles
    /// the card, so a click on it while open closes it once and for all).
    case keeps
    /// The card closes and the event goes on to its target (a click anywhere else: the editor gets its caret).
    case closesAndPassesOn
    /// The card closes and the event ends there (Esc).
    case closesAndConsumes

    /// The kind of event the panel's monitor sees.
    enum Event: Sendable, Equatable {
        case mouseDown
        /// Esc with no modifier, not while an input method is composing.
        case escape
        case otherKey
    }

    /// `inWindow`: the event is for the card's window or the card itself. Esc in another window (Settings, another
    /// project window) is that window's and keeps the card (review A m2).
    static func route(for event: Event, onCard: Bool, onAnchor: Bool, inWindow: Bool = true) -> Self {
        switch event {
        case .mouseDown:
            onCard || onAnchor ? .keeps : .closesAndPassesOn
        case .escape:
            inWindow ? .closesAndConsumes : .keeps
        case .otherKey:
            .keeps
        }
    }
}
