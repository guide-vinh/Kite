import Foundation
import Testing

/// KX-01: htop and fzf are looked up on the login-shell PATH (Supervisor decision 2026-11-20), the other scripts on
/// the system default path. Nothing here runs the developer's shell: the PATH parsing and the directory lookup are
/// checked on fixed input and a temp directory.
@Suite("Program lookup")
struct ProgramLookupTests {
    private static let separator = Character(UnicodeScalar(LoginShellPath.separator))

    @Test func onlyHtopAndFzfUseTheLoginShellPath() {
        let catalog = [
            SessionScriptCatalog.vim, SessionScriptCatalog.less, SessionScriptCatalog.gitLogPatch,
            SessionScriptCatalog.gitDiff, SessionScriptCatalog.htop, SessionScriptCatalog.fzf,
        ]
        let loginShell = catalog.filter { $0.lookup == .loginShellPath }.map(\.name)
        #expect(loginShell == ["htop", "fzf"])
    }

    @Test func htopShowsOnlyLaunchd() {
        #expect(SessionScriptCatalog.htop.arguments.suffix(2) == ["-p", "1"])
    }

    @Test func pathIsTheTextBetweenTheFirstTwoSeparators() {
        let output = "rc file says hi\r\n\(Self.separator)/a/bin:/b/bin\(Self.separator)prompt% \(Self.separator)x"
        #expect(LoginShellPath.path(in: Array(output.utf8)) == "/a/bin:/b/bin")
    }

    @Test(arguments: ["", "no separator", "\(separator)/a/bin", "\(separator)\(separator)after"])
    func noPathWithoutTwoSeparatorsOrWithNothingBetween(output: String) {
        #expect(LoginShellPath.path(in: Array(output.utf8)) == nil)
    }

    @Test func executableIsFoundInTheFirstDirectoryOfThePathThatHasIt() throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "KiteProgramLookup-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) } // Best effort: a leftover temp directory is harmless.
        let empty = root.appending(path: "empty", directoryHint: .isDirectory)
        let first = root.appending(path: "first", directoryHint: .isDirectory)
        let second = root.appending(path: "second", directoryHint: .isDirectory)
        for directory in [empty, first, second] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        for directory in [first, second] {
            let file = directory.appending(path: "kite-probe").path(percentEncoded: false)
            #expect(FileManager.default.createFile(
                atPath: file,
                contents: Data(),
                attributes: [.posixPermissions: 0o755]
            ))
        }
        let path = [empty, first, second].map { $0.path(percentEncoded: false) }.joined(separator: ":")
        let found = try #require(SystemPath.executable(named: "kite-probe", onPath: path))
        #expect(found.deletingLastPathComponent().lastPathComponent == "first")
        #expect(SystemPath.executable(named: "kite-missing", onPath: path) == nil)
    }

    @Test func aLoginShellProgramsPathAndDirectoryAreSecrets() {
        let directory = FileManager.default.temporaryDirectory
        let program = URL(filePath: "/kite-tools/bin/htop", directoryHint: .notDirectory)
        let secrets = RecordingSecrets.collect(directory: directory, environment: [:], program: program)
        #expect(secrets.contains("/kite-tools/bin/htop"))
        #expect(secrets.contains("/kite-tools/bin/"))
        #expect(!RecordingSecrets.collect(directory: directory, environment: [:]).contains("/kite-tools/bin/"))
    }
}
