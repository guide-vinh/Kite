import CoreKit
import Foundation

/// One zsh wrapper file (brief 49 Peer 1): the resource it ships as (no leading dot: SwiftPM drops hidden files) and
/// the name it is installed under.
struct ShellIntegrationScript: Sendable, Equatable {
    /// The wrapper files, in the order zsh reads them.
    static let zsh: [ShellIntegrationScript] = ["zshenv", "zprofile", "zshrc", "zlogin"].map {
        ShellIntegrationScript(resourceName: $0, installedName: hiddenFilePrefix + $0)
    }

    private static let hiddenFilePrefix = "."
    /// Where the files sit among TerminalKit's resources when the build keeps the folders.
    private static let resourceSubdirectory = "ShellIntegration/zsh"

    let resourceName: String
    let installedName: String

    /// The file's bytes from `bundle` (TerminalKit's own by default).
    func contents(in bundle: Bundle = .module) throws(ShellIntegrationError) -> Data {
        let url = bundle.url(forResource: resourceName, withExtension: nil)
            ?? bundle.url(forResource: resourceName, withExtension: nil, subdirectory: Self.resourceSubdirectory)
        guard let url, let data = try? Data(contentsOf: url) else {
            // The read error itself says no more than "missing" here: the file ships inside the app.
            throw .scriptUnavailable(resourceName)
        }
        return data
    }
}
