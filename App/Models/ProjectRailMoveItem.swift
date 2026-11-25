/// One Move Up / Move Down item of a rail tile's context menu and VoiceOver actions (`ProjectRailGroupMove`).
struct ProjectRailMoveItem: Sendable, Equatable {
    enum Direction: Sendable, Equatable, CaseIterable {
        case up
        case down

        /// The group offset: one group up or down.
        var offset: Int {
            switch self {
            case .up: -1
            case .down: 1
            }
        }
    }

    let direction: Direction
    /// Whether the group can move that way (the menu shows it disabled at an end; VoiceOver does not offer it).
    let isEnabled: Bool
}
