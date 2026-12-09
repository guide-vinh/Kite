/// What a click outside a popup card does (UX1-05, Lead decision). The centred, dimmed cards (Quick Open, Search
/// Everywhere, Find in Files, Go to Line, the project switcher, the discard and amend cards) are modal: the click only
/// closes them. The anchored branch popup and Command History, which leave the window around them in use, close and let
/// the same click reach the view under it (a terminal pill, the terminal), so it needs no second click.
enum PopupOutsideClick: Sendable, Equatable {
    case closes
    case closesAndPassesThrough
}
