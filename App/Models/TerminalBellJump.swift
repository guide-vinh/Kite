import Foundation

/// The maximized terminal header's bell button (step 42 verify finding 5): while a window's terminal is maximized the
/// rail is hidden, so a bell in another project of the same window would show nowhere. The header then shows a bell
/// button for the first such project (rail order); clicking it makes that project active in the window, as clicking
/// its rail tile does (`activate`). Tooltip and VoiceOver label: "Terminal bell in <project>".
struct TerminalBellJump {
    /// The project the button makes active.
    let project: URL
    /// Its name, as its rail tile shows it.
    let projectName: String
    /// Makes `project` the window's active project (the rail tile's path).
    let activate: @MainActor () -> Void

    /// The project the button is for: only while the window's terminal is maximized, the first project of
    /// `windowProjects` (the window's projects in rail order) other than `active` whose terminal has a bell mark; else
    /// `nil` (no button). The active project's own marks never count: its tabs show them in the header.
    static func target(
        isMaximized: Bool,
        active: URL?,
        windowProjects: [URL],
        hasBellMark: (URL) -> Bool
    ) -> URL? {
        guard isMaximized, let active else {
            return nil
        }
        return windowProjects.first { $0 != active && hasBellMark($0) }
    }

    /// "Terminal bell in <project>": the tooltip and the VoiceOver label. `bundle` selects the string table (a
    /// language's `.lproj` in tests).
    func label(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "terminal.bellJump.help", defaultValue: "Terminal bell in \(projectName)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }
}
