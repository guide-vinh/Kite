import CoreKit
import Foundation

/// Scripted `ShellIntegrationInstalling`: answers with the folder it was given, or throws `error`; records the folders.
actor FakeShellIntegrationInstaller: ShellIntegrationInstalling {
    private let error: ShellIntegrationError?
    private(set) var folders: [URL] = []

    init(error: ShellIntegrationError? = nil) {
        self.error = error
    }

    func install(into folder: URL) async throws(ShellIntegrationError) -> ShellIntegrationSetup {
        folders.append(folder)
        if let error {
            throw error
        }
        return ShellIntegrationSetup(wrapperFolder: folder)
    }
}
