import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// A10: the shell sees Kite as its terminal (`TERM_PROGRAM`, `TERM_PROGRAM_VERSION` from the App's bundle), and none of
/// the variables another terminal or a multiplexer left in the environment Kite was started from. Nothing else goes.
struct TerminalEnvironmentIdentityTests {
    private static let kite = TerminalProgramIdentity(name: "Kite", version: "0.1.0")
    private static let present = POSIXLocaleAvailability { _ in true }

    private func build(
        _ variables: [String: String], overrides: [String: String] = [:], program: TerminalProgramIdentity? = kite
    ) -> [String: String] {
        TerminalEnvironmentBuilder.variables(
            shellVariables: variables, overrides: overrides, locale: Locale(identifier: "en_US"),
            localeAvailability: Self.present, program: program
        )
    }

    /// What a shell started from iTerm2, kitty, WezTerm, Ghostty, VS Code, Windows Terminal or tmux inherits.
    private static let otherTerminals: [String: String] = [
        "TERM_PROGRAM": "iTerm.app", "TERM_PROGRAM_VERSION": "3.5.0", "LC_TERMINAL": "iTerm2",
        "LC_TERMINAL_VERSION": "3.5.0", "ITERM_SESSION_ID": "w0t0p0", "ITERM_PROFILE": "Default",
        "KITTY_WINDOW_ID": "1", "KITTY_PID": "42", "WEZTERM_PANE": "0", "ALACRITTY_WINDOW_ID": "7",
        "GHOSTTY_RESOURCES_DIR": "/g", "GHOSTTY_BIN_DIR": "/g/bin", "VSCODE_INJECTION": "1",
        "VSCODE_GIT_IPC_HANDLE": "/s", "TERM_SESSION_ID": "w0t0p0:1", "WT_SESSION": "id", "WT_PROFILE_ID": "p",
        "TERMINAL_EMULATOR": "JetBrains-JediTerm", "KONSOLE_VERSION": "230", "VTE_VERSION": "7000",
        "COLORFGBG": "15;0", "WINDOWID": "9", "TMUX": "/tmp/tmux-1/default,1,0", "TMUX_PANE": "%1", "STY": "1.s",
        "ZELLIJ": "0", "ZELLIJ_SESSION_NAME": "s",
    ]

    @Test func setsKiteAsTheTerminalProgram() {
        let result = build(["PATH": "/a"])
        #expect(result["TERM_PROGRAM"] == "Kite")
        #expect(result["TERM_PROGRAM_VERSION"] == "0.1.0")
    }

    @Test func kiteOverridesAnInheritedTerminalProgram() {
        let result = build(["TERM_PROGRAM": "iTerm.app", "TERM_PROGRAM_VERSION": "3.5.0"])
        #expect(result["TERM_PROGRAM"] == "Kite")
        #expect(result["TERM_PROGRAM_VERSION"] == "0.1.0")
    }

    @Test func stripsEveryOtherTerminalsVariable() {
        let result = build(Self.otherTerminals)
        for key in Self.otherTerminals.keys where !key.hasPrefix("TERM_PROGRAM") {
            #expect(result[key] == nil, "\(key)")
        }
        #expect(result.keys.filter { $0.hasPrefix("TERM_PROGRAM") }.sorted() == [
            "TERM_PROGRAM",
            "TERM_PROGRAM_VERSION",
        ])
    }

    @Test func withoutAnIdentityNothingIsSetAndTheInheritedOnesStillGo() {
        let result = build(Self.otherTerminals, program: nil)
        #expect(result.keys.allSatisfy { Self.otherTerminals[$0] == nil }, "\(result.keys.sorted())")
        #expect(result["TERM"] == "xterm-256color")
    }

    @Test func anEmptyVersionSetsOnlyTheName() {
        let result = build([:], program: TerminalProgramIdentity(name: "Kite", version: ""))
        #expect(result["TERM_PROGRAM"] == "Kite")
        #expect(result["TERM_PROGRAM_VERSION"] == nil)
    }

    /// Look-alike names, the user's own variables and the locale stay; an explicit override still wins.
    @Test func nothingElseIsRemoved() {
        let kept = [
            "PATH": "/a:/b", "HOME": "/h", "TERMINFO_DIRS": "/t", "TERMINAL": "x", "LC_ALL": "C", "LANG": "C",
            "MY_TMUX_THEME": "dark", "SHELL": "/bin/zsh", "NVM_DIR": "/n", "EDITOR": "vi",
        ]
        let result = build(kept.merging(Self.otherTerminals) { own, _ in own })
        for (key, value) in kept {
            #expect(result[key] == value, "\(key)")
        }
        let overridden = build(Self.otherTerminals, overrides: ["TERM_PROGRAM": "Test", "TMUX": "kept"])
        #expect(overridden["TERM_PROGRAM"] == "Test")
        #expect(overridden["TMUX"] == "kept")
    }
}
