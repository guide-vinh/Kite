import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `ShellIntegrationInstaller` (brief 49 Peer 1) in a temp folder: four dotfiles from the shipped scripts, 0600 in a
/// 0700 folder, rewritten only when their bytes differ, and a typed error when the folder cannot be written.
struct ShellIntegrationInstallerTests {
    private static let installedNames = [".zshenv", ".zprofile", ".zshrc", ".zlogin"]

    private static func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "ShellIntegrationInstallerTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func permissions(of url: URL) throws -> Int16? {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return (attributes[.posixPermissions] as? NSNumber)?.int16Value
    }

    private static func setPermissions(_ permissions: Int16, of url: URL) throws {
        let path = url.path(percentEncoded: false)
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: path)
    }

    private static func fileNumber(of url: URL) throws -> Int? {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return (attributes[.systemFileNumber] as? NSNumber)?.intValue
    }

    @Test func writesTheFourWrapperFilesPrivately() async throws {
        let root = try Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: root) } // test cleanup; failure is harmless
        let folder = root.appending(
            path: "Application Support/app.id/ShellIntegration/zsh", directoryHint: .isDirectory
        )
        let setup = try await ShellIntegrationInstaller().install(into: folder)
        #expect(setup.wrapperFolder == folder)
        #expect(try Self.permissions(of: folder) == 0o700)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        #expect(Set(names) == Set(Self.installedNames))
        for (script, name) in zip(ShellIntegrationScript.zsh, Self.installedNames) {
            let file = folder.appending(path: name)
            #expect(try Self.permissions(of: file) == 0o600)
            #expect(try Data(contentsOf: file) == script.contents())
        }
        let zshrc = try String(contentsOf: folder.appending(path: ".zshrc"), encoding: .utf8)
        #expect(zshrc.contains("precmd_functions"))
    }

    @Test func rewritesOnlyFilesThatChanged() async throws {
        let folder = try Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) } // test cleanup; failure is harmless
        let installer = ShellIntegrationInstaller()
        _ = try await installer.install(into: folder)
        let zshenv = folder.appending(path: ".zshenv")
        let zshrc = folder.appending(path: ".zshrc")
        let untouched = try Self.fileNumber(of: zshenv)
        try Data("# edited by hand\n".utf8).write(to: zshrc)
        try Self.setPermissions(0o644, of: zshrc)
        let edited = try Self.fileNumber(of: zshrc)
        try Self.setPermissions(0o755, of: folder)

        _ = try await installer.install(into: folder)
        #expect(try Self.fileNumber(of: zshenv) == untouched)
        #expect(try Self.fileNumber(of: zshrc) != edited)
        #expect(try Data(contentsOf: zshrc) == ShellIntegrationScript.zsh[2].contents())
        #expect(try Self.permissions(of: zshrc) == 0o600)
        #expect(try Self.permissions(of: folder) == 0o700)
    }

    @Test func anUnwritableFolderIsATypedError() async throws {
        let root = try Self.temporaryFolder()
        defer {
            // Make it removable again; test cleanup, failure is harmless.
            try? Self.setPermissions(0o700, of: root)
            try? FileManager.default.removeItem(at: root)
        }
        try Self.setPermissions(0o500, of: root)
        let folder = root.appending(path: "zsh", directoryHint: .isDirectory)
        await #expect(throws: ShellIntegrationError.cannotWrite(folder: folder)) {
            try await ShellIntegrationInstaller().install(into: folder)
        }
        #expect(ShellIntegrationError.cannotWrite(folder: folder).errorDescription?.contains("“zsh”") == true)
    }

    @Test func aMissingScriptIsATypedError() async throws {
        let folder = try Self.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) } // test cleanup; failure is harmless
        let missing = ShellIntegrationScript(resourceName: "no-such-script", installedName: ".zshenv")
        let installer = ShellIntegrationInstaller(scripts: [missing], bundle: Bundle(for: BundleMarker.self))
        await #expect(throws: ShellIntegrationError.scriptUnavailable("no-such-script")) {
            try await installer.install(into: folder)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)).isEmpty)
    }
}

/// A class of the test bundle, to name a bundle without the scripts.
private final class BundleMarker {}
