import Foundation

/// The question shown before an update relaunch while terminals run commands (UPDATEWAIT): how many, which tabs (with
/// their project and processes), and that the commands stop when Kite restarts. Process names, tab titles and project
/// names are data, never localization keys.
struct UpdateWaitPrompt: Sendable, Equatable, Identifiable {
    /// Between process names, and between the lines of the message (same in every language).
    private static let nameSeparator = ", "
    private static let lineSeparator = "\n"
    private static let paragraphSeparator = "\n\n"

    let id = UUID()
    /// The app's name (`Bundle.main`, from the composition root), as the message says it restarts.
    let appName: String
    let entries: [TerminalBusyTab]

    /// "N terminals are still running commands."
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "update.wait.title \(entries.count)", table: "Terminal", bundle: bundle, locale: locale)
    }

    /// "Kite restarts to update and these commands will stop.", then one line per busy tab
    /// (`<project> — <tab>: <processes>`).
    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let intro = String(
            localized: "update.wait.message \(appName)", table: "Terminal", bundle: bundle, locale: locale
        )
        let lines = entries.map { line(for: $0, bundle: bundle, locale: locale) }
        return ([intro] + [lines.joined(separator: Self.lineSeparator)]).joined(separator: Self.paragraphSeparator)
    }

    private func line(for entry: TerminalBusyTab, bundle: Bundle, locale: Locale) -> String {
        let names = entry.processNames.isEmpty
            ? String(localized: "terminal.terminate.unnamedProcess", table: "Terminal", bundle: bundle, locale: locale)
            : entry.processNames.joined(separator: Self.nameSeparator)
        let title = entry.title
        guard let project = entry.projectName else {
            return String(
                localized: "terminal.terminate.line \(title) \(names)", table: "Terminal", bundle: bundle,
                locale: locale
            )
        }
        return String(
            localized: "terminal.terminate.lineInProject \(project) \(title) \(names)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }
}
