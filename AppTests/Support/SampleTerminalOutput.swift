import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftTerm
@testable import TerminalKit

/// Tabs whose views are REAL terminal views of `engine` (from `SwiftTermSessionProvider` or
/// `KiteTerminalSessionProvider`, never started, so no shell runs) wrapped in `FakeTerminalSession`s. Themes reach the
/// real view through `apply(theme:)` (from the tab's configuration and on appearance change), fonts through
/// `apply(fontName:size:)`; sample ANSI output is fed once the views are sized in the window: SwiftTerm's public
/// `feed(text:)`, or the Kite engine's `feed(_:)` (the bytes a started session's output pump would hand it).
/// Snapshot renders keep the default, SwiftTerm; App tests pass each engine (TE-MIG-03).
@MainActor
final class SampleTerminalOutput {
    let engine: TerminalEngineChoice
    private(set) var realSessions: [any TerminalSession] = []
    private var fakes: [FakeTerminalSession] = []
    private let provider: any TerminalSessionProvider
    /// Where `feedAsOutput` feeds the Kite engine: serial, so chunks keep their order, as on the PTY reader thread.
    private let outputQueue = DispatchQueue(label: "SampleTerminalOutput.output")

    init(engine: TerminalEngineChoice = .swiftTerm) {
        self.engine = engine
        let loggers = LoggerFactory(subsystem: "KiteSnapshots")
        provider = switch engine {
        case .swiftTerm: SwiftTermSessionProvider(loggerFactory: loggers)
        case .kite: KiteTerminalSessionProvider(loggerFactory: loggers)
        }
    }

    /// One fake session per title, each showing a real (unstarted) terminal view of `engine`.
    func sessions(titles: [String]) -> [FakeTerminalSession] {
        titles.map { title in
            let real = provider.makeSession(configuration: Self.configuration)
            realSessions.append(real)
            let fake = FakeTerminalSession(title: title, view: real.view)
            fake.onApplyTheme = { theme in real.apply(theme: theme) }
            fake.onApplyFont = { name, size in real.apply(fontName: name, size: size) }
            fake.onApplyCursor = { cursor in real.apply(cursor: cursor) }
            fakes.append(fake)
            return fake
        }
    }

    /// Installs the theme each tab was configured with (as the real sessions do at creation from their
    /// configuration), then writes the sample into every real view (call after the window has laid them out).
    func feedSample(_ text: String = sample) {
        for (fake, real) in zip(fakes, realSessions) {
            if let theme = fake.configuration?.theme {
                real.apply(theme: theme)
            }
            if let cursor = fake.configuration?.cursor {
                real.apply(cursor: cursor)
            }
            Self.feed(text, into: real)
        }
    }

    /// Writes `text` into `session`'s real view, whichever engine made it.
    static func feed(_ text: String, into session: any TerminalSession) {
        if let view = session.view as? TerminalView {
            view.feed(text: text)
        } else if let kite = session as? KiteTerminalSession {
            kite.engine.feed(Array(text.utf8))
        }
    }

    /// Writes `text` into `session` the way a started session's output reaches it (brief KX-06): the Kite engine is
    /// fed on `outputQueue`, a serial queue off the main thread, as `KiteOutputPump` feeds it on the PTY reader
    /// thread (the view draws on its own display link); SwiftTerm's view is fed on the main thread, as its
    /// `LocalProcess` delivers output on the main queue.
    func feedAsOutput(_ text: String, into session: any TerminalSession) {
        guard let kite = session as? KiteTerminalSession else {
            Self.feed(text, into: session)
            return
        }
        let engine = kite.engine, bytes = Array(text.utf8)
        outputQueue.async {
            engine.feed(bytes)
        }
    }

    /// Each real view's column count (the engine's grid, from the view's laid-out width and the cell width).
    var columns: [Int] {
        realSessions.compactMap { session in
            if let view = session.view as? TerminalView {
                return view.getTerminal().cols
            }
            return (session as? KiteTerminalSession)?.engine.gridSize.columns
        }
    }

    private static let configuration = TerminalConfiguration(
        workingDirectory: FileManager.default.temporaryDirectory,
        shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
        fontName: NSFont.monospacedSystemFont(ofSize: Layout.terminalDefaultFontSize, weight: .regular).fontName,
        fontSize: Layout.terminalDefaultFontSize
    )

    private static let esc = "\u{1B}["

    private static func sgr(_ code: String, _ text: String) -> String {
        "\(esc)\(code)m\(text)\(esc)0m"
    }

    /// A build that fails, then the shell exits with code 1 (the exited tab's render): neutral sample text.
    static var exitedSample: String {
        let lines = [
            sgr("1;32", "user@mac") + " " + sgr("1;34", "~/Developer/Kite") + " % make run",
            "Building Kite (Debug)…",
            sgr("31", "error:") + " App/Views/SampleView.swift:12: cannot find 'sampleValue' in scope",
            "make: *** [run] Error 1",
            "% exit 1",
        ]
        return lines.joined(separator: "\r\n")
    }

    /// Typical session output: prompt, `git status`, `ls --color`, a test run, all 16 colors, bold and dim.
    /// Shown without a window status beside it (`f-terminal*`, the frame benchmark), so its prompt and listing are
    /// free.
    static var sample: String {
        let lines = [
            prompt("(main ↑2)") + " % git status -s",
            sgr("32", " M") + " App/Views/FileTreeRowView.swift",
            sgr("32", "A ") + " App/Constants/TerminalPalette.swift",
            sgr("31", "??") + " docs/notes.md",
        ] + body
        return lines.joined(separator: "\r\n")
    }

    /// The same session for a window whose version control status is `status`: the prompt's branch, ahead/behind and
    /// operation and the `git status -s` listing are the ones the window shows (`SampleGitStatusText`; brief 43 Peer 6
    /// item 2). Colours as git's: index letter green, worktree letter, `??` and `U` red.
    static func sample(matching status: GitRepositoryStatus) -> String {
        let changes = SampleGitStatusText.shortLines(for: status).map { line in
            let indexColour = line.index == "?" || line.index == "U" ? "31" : "32"
            return sgr(indexColour, line.index) + sgr("31", line.worktree) + " " + line.path
        }
        let lines = [prompt(SampleGitStatusText.promptLabel(for: status)) + " % git status -s"] + changes + body
        return lines.joined(separator: "\r\n")
    }

    /// Writes `sample(matching: status)` into every real view (see `feedSample(_:)`).
    func feedSample(matching status: GitRepositoryStatus) {
        feedSample(Self.sample(matching: status))
    }

    private static func prompt(_ label: String?) -> String {
        let base = sgr("1;32", "user@mac") + " " + sgr("1;34", "~/Developer/Kite")
        return label.map { base + " " + sgr("33", $0) } ?? base
    }

    /// After the status: `ls --color`, a test run, all 16 colors, bold and dim.
    private static var body: [String] {
        let names = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
        let normal = names.enumerated().map { sgr("\(30 + $0.offset)", $0.element) }.joined(separator: " ")
        let bright = names.enumerated().map { sgr("\(90 + $0.offset)", "br\($0.element)") }.joined(separator: " ")
        return [
            "% ls",
            sgr("1;34", "App") + "  " + sgr("1;34", "Packages") + "  " + sgr("32", "Makefile") + "  project.yml  "
                + sgr("35", "Kite.xcodeproj"),
            "% make test",
            sgr("32", "✔") + " Test run with 247 tests passed " + sgr("2", "(dim: after 6.9 seconds)"),
            sgr("33", "warning:") + " 0 warning lines · " + sgr("31", "error:") + " none · " + sgr("36", "info:") +
                " ok",
            normal,
            bright,
            sgr("1", "bold default") + "  " + sgr("2", "dim default (SGR 2)") + "  " + sgr("7", " inverse "),
            "% ",
        ]
    }
}
