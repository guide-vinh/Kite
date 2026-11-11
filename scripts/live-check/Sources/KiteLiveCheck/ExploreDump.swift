import Foundation
import LiveCheckCore

/// The text `explore` writes: a header, the window list (CGWindowList: id, title, bounds, on screen), an
/// Accessibility dump of every window, and the whole menu bar. Read-only.
@MainActor
struct ExploreDump {
    let pid: pid_t

    func text(header: [String]) -> String {
        var sections = ["# kite-live-check explore"] + header
        sections.append("")
        sections.append(windowList())
        let app = AXElement.application(pid: pid)
        let windows = app.windows
        sections.append("")
        sections.append("## Accessibility windows (\(windows.count))")
        for (index, window) in windows.enumerated() {
            sections.append("### window \(index + 1): \(window.title ?? "untitled")")
            sections.append(AXTreeDump.dump(window))
        }
        sections.append("")
        sections.append("## Menu bar")
        sections.append(MenuBarDump.dump(app))
        return sections.joined(separator: "\n") + "\n"
    }

    private func windowList() -> String {
        let windows = WindowLocator.allWindows(pid: pid)
        var lines = ["## Window list (\(windows.count), layer 0, CGWindowList)"]
        for window in windows {
            let box = window.bounds
            let bounds = "x \(Int(box.minX)) y \(Int(box.minY)) w \(Int(box.width)) h \(Int(box.height))"
            let title = window.title.map { "\"\($0)\"" } ?? "(title unreadable without Screen Recording)"
            lines.append("id \(window.id)  \(title)  \(bounds)  on screen: \(window.isOnScreen)")
        }
        return lines.joined(separator: "\n")
    }
}
