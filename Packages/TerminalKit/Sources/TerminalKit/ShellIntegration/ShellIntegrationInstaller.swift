import CoreKit
import Foundation

/// Writes the zsh wrapper files (`.zshenv`, `.zprofile`, `.zshrc`, `.zlogin`) into a folder at launch (brief 49
/// Peer 1, FR-TERM-19). The App passes `Application Support/<bundle id>/ShellIntegration/zsh`.
///
/// The folder is made private (0700) and each file 0600. A file is rewritten only when its bytes differ from the
/// script Kite ships (atomically, so a shell starting meanwhile never reads half a file). Never reads or writes
/// anything outside the folder; file contents are never logged.
public actor ShellIntegrationInstaller: ShellIntegrationInstalling {
    static let folderPermissions: Int16 = 0o700
    static let filePermissions: Int16 = 0o600

    private let scripts: [ShellIntegrationScript]
    private let bundle: Bundle

    public init() {
        self.init(scripts: ShellIntegrationScript.zsh, bundle: .module)
    }

    init(scripts: [ShellIntegrationScript], bundle: Bundle) {
        self.scripts = scripts
        self.bundle = bundle
    }

    /// Installs the wrapper into `folder` (created with its parents when missing) and returns the setup sessions
    /// start zsh with.
    public func install(into folder: URL) throws(ShellIntegrationError) -> ShellIntegrationSetup {
        var files: [(name: String, data: Data)] = []
        for script in scripts {
            try files.append((script.installedName, script.contents(in: bundle)))
        }
        let manager = FileManager.default
        do {
            try prepare(folder, manager: manager)
            for file in files {
                try write(file.data, to: folder.appending(path: file.name, directoryHint: .notDirectory), manager)
            }
        } catch {
            throw .cannotWrite(folder: folder)
        }
        return ShellIntegrationSetup(wrapperFolder: folder)
    }

    private func prepare(_ folder: URL, manager: FileManager) throws {
        try manager.createDirectory(
            at: folder,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: Self.folderPermissions]
        )
        try setPermissions(Self.folderPermissions, of: folder, manager)
    }

    /// Writes `data` unless the file already holds exactly it; either way the file ends up 0600.
    private func write(_ data: Data, to file: URL, _ manager: FileManager) throws {
        // A missing or unreadable file reads as nil and is written.
        if (try? Data(contentsOf: file)) != data {
            try data.write(to: file, options: .atomic)
        }
        try setPermissions(Self.filePermissions, of: file, manager)
    }

    private func setPermissions(_ permissions: Int16, of url: URL, _ manager: FileManager) throws {
        let path = url.path(percentEncoded: false)
        let current = (try manager.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber)?.int16Value
        if current != permissions {
            try manager.setAttributes([.posixPermissions: permissions], ofItemAtPath: path)
        }
    }
}
