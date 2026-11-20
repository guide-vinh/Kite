/// Which of the three template images the menu bar icon shows (step 51): any session that needs the user wins, then any
/// that works; otherwise (also with no session) idle.
enum MenuBarIconState: Sendable, Equatable {
    case idle
    case working
    case attention

    init(states: [MenuBarSessionState]) {
        if states.contains(.needsYou) {
            self = .attention
        } else if states.contains(where: \.isWorking) {
            self = .working
        } else {
            self = .idle
        }
    }
}
