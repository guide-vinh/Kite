import Foundation

/// Where a script's program is looked up when it is recorded. Replay needs no program: it reads the fixtures.
enum ProgramLookup: Sendable, Equatable {
    /// The system default path only (`SystemPath`): vim, less, git.
    case systemPath
    /// The recording machine's login-shell PATH (`LoginShellPath`), for programs that are not part of the system
    /// (htop, fzf; Supervisor decision 2026-11-20).
    case loginShellPath

    /// The executable called `name`, or `nil` when it is not on this lookup's PATH.
    func executable(named name: String) async -> URL? {
        switch self {
        case .systemPath: SystemPath.executable(named: name)
        case .loginShellPath: await LoginShellPath.executable(named: name)
        }
    }
}
