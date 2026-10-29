import Foundation
import ProcessKit
import Testing

struct LoginShellResolverTests {
    @Test func usesShellVariableWhenExecutable() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let envShell = try directory.makeFile("env-shell", executable: true)
        let accountShell = try directory.makeFile("account-shell", executable: true)
        let resolver = LoginShellResolver(environment: ["SHELL": envShell.path]) { accountShell.path }
        #expect(resolver.resolve()?.path == envShell.path)
    }

    @Test func fallsBackToAccountShellWhenShellVariableMissing() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let accountShell = try directory.makeFile("account-shell", executable: true)
        let resolver = LoginShellResolver(environment: [:]) { accountShell.path }
        #expect(resolver.resolve()?.path == accountShell.path)
    }

    @Test func fallsBackToAccountShellWhenShellVariableNotExecutable() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let plainFile = try directory.makeFile("not-executable", executable: false)
        let accountShell = try directory.makeFile("account-shell", executable: true)
        let resolver = LoginShellResolver(environment: ["SHELL": plainFile.path]) { accountShell.path }
        #expect(resolver.resolve()?.path == accountShell.path)
    }

    @Test func fallsBackWhenShellVariableIsMissingFileOrRelative() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let accountShell = try directory.makeFile("account-shell", executable: true)
        let missing = directory.url.appendingPathComponent("missing").path
        for value in [missing, "", "account-shell"] {
            let resolver = LoginShellResolver(environment: ["SHELL": value]) { accountShell.path }
            #expect(resolver.resolve()?.path == accountShell.path)
        }
    }

    @Test func bothInvalidReturnsNil() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let plainFile = try directory.makeFile("not-executable", executable: false)
        let resolver = LoginShellResolver(environment: ["SHELL": plainFile.path]) { plainFile.path }
        #expect(resolver.resolve() == nil)
        #expect(LoginShellResolver(environment: [:]) { nil }.resolve() == nil)
    }

    @Test func directoryIsRejected() throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let folder = try directory.makeDirectory("shell-dir")
        // Directories have the execute (search) bit set; they must still be rejected.
        #expect(FileManager.default.isExecutableFile(atPath: folder.path))
        let resolver = LoginShellResolver(environment: ["SHELL": folder.path]) { folder.path }
        #expect(resolver.resolve() == nil)
    }

    @Test func accountShellPathReadsUserDatabase() throws {
        let path = try #require(LoginShellResolver.accountShellPath())
        #expect((path as NSString).isAbsolutePath)
    }
}
