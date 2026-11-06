/// What a mode-only change means to the user.
enum DiffModeChange: Sendable, Equatable {
    case becameExecutable
    case noLongerExecutable
    case other

    private static let regularMode = "100644"
    private static let executableMode = "100755"

    init(old: String, new: String) {
        switch (old, new) {
        case (Self.regularMode, Self.executableMode): self = .becameExecutable
        case (Self.executableMode, Self.regularMode): self = .noLongerExecutable
        default: self = .other
        }
    }
}
