import CoreKit

/// The sample shell session drawn by the Settings terminal preview: a prompt, `git status` and a test run, using the
/// default foreground and several ANSI colours, then an idle prompt where the preview shows the cursor.
///
/// This is terminal *content* (commands, paths and git's own output, which git prints in English), not app UI text,
/// so it is not in a string table; the preview's accessibility label is localized instead.
enum TerminalPreviewSample {
    /// Where a segment takes its colour from in a `TerminalTheme`.
    enum Ink: Sendable, Equatable {
        case foreground
        case red, green, yellow, blue, magenta, cyan
        case brightBlack
    }

    struct Segment: Sendable, Equatable {
        let text: String
        let ink: Ink
    }

    /// The preview's lines, top to bottom. The last is an idle prompt: the preview draws the cursor after it.
    static let lines: [[Segment]] = [
        [.init(text: "~/Developer/Kite", ink: .blue), .init(text: " main", ink: .magenta),
         .init(text: " ❯ ", ink: .green), .init(text: "git status --short", ink: .foreground)],
        [.init(text: " M ", ink: .red), .init(text: "App/KiteApp.swift", ink: .foreground)],
        [.init(text: "A  ", ink: .green), .init(text: "App/Views/Settings/SettingsView.swift", ink: .foreground)],
        [.init(text: "?? ", ink: .brightBlack), .init(text: "docs/notes.md", ink: .foreground)],
        [.init(text: "~/Developer/Kite", ink: .blue), .init(text: " main", ink: .magenta),
         .init(text: " ❯ ", ink: .green), .init(text: "make test", ink: .foreground)],
        [.init(text: "✔ ", ink: .green), .init(text: "All tests passed", ink: .foreground),
         .init(text: " (1 warning approved)", ink: .yellow), .init(text: " 4.2s", ink: .cyan)],
        [.init(text: "~/Developer/Kite", ink: .blue), .init(text: " main", ink: .magenta),
         .init(text: " ❯ ", ink: .green)],
    ]

    /// The colour of `ink` in `theme`.
    static func color(of ink: Ink, in theme: TerminalTheme) -> TerminalColor {
        switch ink {
        case .foreground: theme.foreground
        case .red: theme.ansi.red
        case .green: theme.ansi.green
        case .yellow: theme.ansi.yellow
        case .blue: theme.ansi.blue
        case .magenta: theme.ansi.magenta
        case .cyan: theme.ansi.cyan
        case .brightBlack: theme.ansi.brightBlack
        }
    }
}
