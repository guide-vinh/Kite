import Foundation

/// Where the shell integration scripts were installed for this app run (FR-TERM-19). A session with a setup and a zsh
/// login shell starts zsh through them; each session makes its own nonce.
public struct ShellIntegrationSetup: Sendable, Equatable {
    /// The folder holding the zsh wrapper files (`.zshenv`, `.zprofile`, `.zshrc`, `.zlogin`).
    public let wrapperFolder: URL

    public init(wrapperFolder: URL) {
        self.wrapperFolder = wrapperFolder
    }
}
