/// The system shells a startup command is tested on, and the temp-home file each reads as a login shell (no developer
/// shell file is ever read: `HOME` and `ZDOTDIR` point into the test's temp directory).
enum StartupCommandShell: String, CaseIterable, Sendable {
    case zsh
    case bash

    var executableName: String {
        rawValue
    }

    var startupFileName: String {
        switch self {
        case .zsh: ".zshrc"
        case .bash: ".bash_profile"
        }
    }
}
