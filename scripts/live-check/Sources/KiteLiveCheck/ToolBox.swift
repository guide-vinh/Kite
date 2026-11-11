import Foundation
import LiveCheckCore

/// External tools the harness runs, located on `PATH` at run time.
struct ToolBox: Sendable {
    let shell: ShellCommand
    private let locator: ExecutableLocator

    init(shell: ShellCommand = ShellCommand()) {
        self.shell = shell
        locator = ExecutableLocator(searchPath: shell.baseEnvironment["PATH"] ?? "") { path in
            FileManager.default.isExecutableFile(atPath: path)
        }
    }

    func tool(_ name: String) throws -> URL {
        guard let url = locator.locate(name) else { throw HarnessError.toolMissing(name) }
        return url
    }

    /// `lsregister` inside the CoreServices framework of the system Library folder, or `nil` when absent.
    func lsregister() -> URL? {
        let manager = FileManager.default
        for library in manager.urls(for: .libraryDirectory, in: .systemDomainMask) {
            let url = library.appendingPathComponent(
                "Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
            )
            if manager.isExecutableFile(atPath: url.path) {
                return url
            }
        }
        return nil
    }
}
