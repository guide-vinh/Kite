/// A diff key that acts on the current hunk (`DiffKeyCommands`).
enum DiffHunkKey: Sendable, Equatable {
    case stageOrUnstage
    case discard
}
