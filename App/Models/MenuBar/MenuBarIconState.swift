/// Which of the three template images the menu bar icon shows (steps 51, 52): any session that needs the user (Needs
/// you or Error) wins, then any that works; otherwise (also with no session) idle.
enum MenuBarIconState: Sendable, Equatable {
    case idle
    case working
    case attention

    init(states: [MenuBarSessionState]) {
        if states.contains(where: \.needsUser) {
            self = .attention
        } else if states.contains(where: \.isWorking) {
            self = .working
        } else {
            self = .idle
        }
    }
}
