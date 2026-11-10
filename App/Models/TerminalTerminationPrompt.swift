import Foundation

/// The question shown before ending terminal sessions whose foreground process is not the idle shell: where the
/// close came from, and which tabs are busy with what. Process names and tab titles are data, never localization keys.
struct TerminalTerminationPrompt: Sendable, Equatable, Identifiable {
    enum Scope: Sendable, Equatable {
        /// One tab is closing (× or ⌘W).
        case tab
        /// The project window is closing.
        case window
        /// Close Project takes one of several projects out of its window (the window stays).
        case project
        /// The app is quitting (every window's busy tabs in one question).
        case quit
    }

    /// Between process names, and between the lines of the message (same in every language).
    private static let nameSeparator = ", "
    private static let lineSeparator = "\n"

    let id = UUID()
    let scope: Scope
    let entries: [TerminalBusyTab]

    /// "Do you want to terminate running processes in this tab / this window / this project / all windows?"
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch scope {
        case .tab:
            String(localized: "terminal.terminate.title.tab", table: "Terminal", bundle: bundle, locale: locale)
        case .window:
            String(localized: "terminal.terminate.title.window", table: "Terminal", bundle: bundle, locale: locale)
        case .project:
            String(localized: "terminal.terminate.title.project", table: "Terminal", bundle: bundle, locale: locale)
        case .quit:
            String(localized: "terminal.terminate.title.quit", table: "Terminal", bundle: bundle, locale: locale)
        }
    }

    /// The tab's process names (`claude, node`); for a window, a project or the quit, one line per busy tab
    /// (`<tab>: claude, node`, prefixed with `<project> — ` when quitting).
    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch scope {
        case .tab:
            entries.map { names(of: $0, bundle: bundle, locale: locale) }.joined(separator: Self.lineSeparator)
        case .window, .project, .quit:
            entries.map { line(for: $0, bundle: bundle, locale: locale) }.joined(separator: Self.lineSeparator)
        }
    }

    private func line(for entry: TerminalBusyTab, bundle: Bundle, locale: Locale) -> String {
        let title = entry.title
        let names = names(of: entry, bundle: bundle, locale: locale)
        guard scope == .quit, let project = entry.projectName else {
            return String(
                localized: "terminal.terminate.line \(title) \(names)",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "terminal.terminate.lineInProject \(project) \(title) \(names)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    private func names(of entry: TerminalBusyTab, bundle: Bundle, locale: Locale) -> String {
        guard !entry.processNames.isEmpty else {
            return String(
                localized: "terminal.terminate.unnamedProcess", table: "Terminal", bundle: bundle, locale: locale
            )
        }
        return entry.processNames.joined(separator: Self.nameSeparator)
    }
}
