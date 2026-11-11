import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// A real zsh for the hosted shell integration tests (brief 49 Peer 1): found by a `PATH` lookup over the system
/// folders, run in a temp `HOME` with an environment built from scratch (no inherited `ZDOTDIR`, `HISTFILE`, or
/// `PATH` beyond the system folders), its user files written by the test. Never reads the real `~`.
@MainActor
struct ZshIntegrationHarness {
    /// Where the user's `ZDOTDIR` comes from in a case.
    enum UserDotDirectory {
        /// No `ZDOTDIR`: the user files are in `HOME`.
        case unset
        /// `ZDOTDIR` in the spawn environment, a subfolder of `HOME`.
        case spawnEnvironment
        /// `HOME/.zshenv` exports `ZDOTDIR` (a subfolder); the other files are there.
        case exportedByZshenv
        /// `ZDOTDIR` in the spawn environment; the `.zshenv` there unsets it, so the other files are in `HOME`
        /// (fix round 2, S3: a user file that unsets `ZDOTDIR` partway).
        case unsetByZshenv
    }

    nonisolated static let prompt = "kite-test> "
    static let dotDirectoryName = "dots"
    nonisolated static let startupFiles = ["zshenv", "zprofile", "zshrc", "zlogin"]

    let root: URL
    let home: URL
    let wrapper: URL
    let probes: URL
    let shell: URL
    let userDotDirectory: UserDotDirectory
    /// Lines appended to a user file, by its name without the dot (`zshenv` …).
    let extraLines: [String: String]

    init(_ userDotDirectory: UserDotDirectory, extraLines: [String: String] = [:]) throws {
        root = try URL(filePath: TerminalTestSupport.physicalPath(of: TerminalTestSupport.makeTemporaryDirectory()))
        home = root.appending(path: "home", directoryHint: .isDirectory)
        wrapper = root.appending(path: "Application Support/test.id/ShellIntegration/zsh", directoryHint: .isDirectory)
        probes = root.appending(path: "probes", directoryHint: .isDirectory)
        shell = try Self.zsh()
        self.userDotDirectory = userDotDirectory
        self.extraLines = extraLines
        for folder in [home, probes, dotDirectory] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try writeUserFiles()
    }

    /// The folder of the user's `.zprofile`, `.zshrc` and `.zlogin` (and `.zshenv`, except when `HOME/.zshenv`
    /// exports `ZDOTDIR`).
    var dotDirectory: URL {
        userDotDirectory == .unset ? home : home.appending(path: Self.dotDirectoryName, directoryHint: .isDirectory)
    }

    /// The history file zsh without Kite uses (`/etc/zshrc`: `${ZDOTDIR:-$HOME}/.zsh_history`).
    var historyFile: URL {
        (userDotDirectory == .unsetByZshenv ? home : dotDirectory).appending(path: ".zsh_history")
    }

    var orderFile: URL {
        home.appending(path: "order")
    }

    func remove() {
        try? FileManager.default.removeItem(at: root) // test cleanup; failure is harmless
    }

    static func zsh() throws -> URL {
        let candidates = try TerminalTestSupport.systemDefaultPath().split(separator: ":").map {
            URL(filePath: String($0), directoryHint: .isDirectory).appending(path: "zsh")
        }
        let shell = candidates.first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
        return try #require(shell, "no zsh in the system folders")
    }

    /// Each user file appends its name to `order`; `.zshrc` also sets a prompt of its own and a `precmd` running
    /// `true` (whose status must not reach the `D` mark).
    private func writeUserFiles() throws {
        let order = orderFile.path(percentEncoded: false)
        for name in Self.startupFiles {
            var body = "print -r -- \(name) >> '\(order)'\n"
            if name == "zshrc" {
                body += "PROMPT='\(Self.prompt)'\nRPROMPT='[r]'\nprecmd() { true }\n"
            }
            var folder = dotDirectory
            if name == "zshenv", userDotDirectory == .exportedByZshenv {
                folder = home
                body += "export ZDOTDIR='\(dotDirectory.path(percentEncoded: false))'\n"
            }
            if userDotDirectory == .unsetByZshenv {
                folder = name == "zshenv" ? dotDirectory : home
                body += name == "zshenv" ? "unset ZDOTDIR\n" : ""
            }
            body += extraLines[name].map { $0 + "\n" } ?? ""
            try Data(body.utf8).write(to: folder.appending(path: "." + name))
        }
    }

    /// The session's configuration: shell integration from `setup` (nil: zsh without Kite).
    func configuration(shellIntegration setup: ShellIntegrationSetup?) throws -> TerminalConfiguration {
        var variables = try [
            "PATH": TerminalTestSupport.systemDefaultPath(),
            "HOME": home.path(percentEncoded: false),
        ]
        if userDotDirectory == .spawnEnvironment || userDotDirectory == .unsetByZshenv {
            variables["ZDOTDIR"] = dotDirectory.path(percentEncoded: false)
        }
        return TerminalConfiguration(
            workingDirectory: home,
            shellEnvironment: ShellEnvironment(shell: shell, variables: variables, source: .loginShell),
            fontName: TerminalTestSupport.missingFontName,
            fontSize: TerminalTestSupport.fontSize,
            shellIntegration: setup
        )
    }

    /// One line that writes what the brief's leak check compares into `probes/<tag>-*.txt`, then `<tag>-done.txt`.
    func probeLine(tag: String) -> String {
        let base = probes.path(percentEncoded: false) + "/" + tag
        return [
            "zsh -c 'print -r -- \"${ZDOTDIR-<unset>}\"; print -r -- $HISTFILE' > '\(base)-child.txt'",
            "setopt > '\(base)-setopt.txt'",
            "print -r -- \"${ZDOTDIR-<unset>}\" \"${(t)ZDOTDIR}\" $HISTFILE > '\(base)-self.txt'",
            "print -r -- $PROMPT $RPROMPT $HISTSIZE $SAVEHIST > '\(base)-prompt.txt'",
            "env | grep -c KITE_ > '\(base)-kite.txt'",
            "print done > '\(base)-done.txt'",
        ].joined(separator: "; ")
    }

    /// The probe files of `tag` by kind (child, setopt, self, prompt, kite).
    func probeResults(tag: String) throws -> [String: String] {
        var results: [String: String] = [:]
        for kind in ["child", "setopt", "self", "prompt", "kite"] {
            results[kind] = try String(contentsOf: probes.appending(path: "\(tag)-\(kind).txt"), encoding: .utf8)
        }
        return results
    }

    func probesDone(tag: String) -> Bool {
        FileManager.default.fileExists(atPath: probes.appending(path: "\(tag)-done.txt").path(percentEncoded: false))
    }

    /// The order file's lines, left in place.
    func order() -> [String] {
        let text = (try? String(contentsOf: orderFile, encoding: .utf8)) ?? "" // missing: no file ran yet
        return text.split(separator: "\n").map(String.init)
    }

    /// The order file's lines; empties it.
    func takeOrder() throws -> [String] {
        let text = (try? String(contentsOf: orderFile, encoding: .utf8)) ?? "" // missing: no file ran yet
        try Data().write(to: orderFile)
        return text.split(separator: "\n").map(String.init)
    }
}
