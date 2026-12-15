import AppKit
@testable import Kite

/// What a window's name sheet did over a short time, for a failing expectation's message: each change of (name
/// prompt set, sheet attached, the window's first responder) with its time in milliseconds (K01 Return-rename).
@MainActor
enum SheetTimeline {
    static let span: Duration = .seconds(2)

    /// Polls every `Poll.interval` for `span` and returns the changes, e.g. `0ms prompt sheet NSTableView`.
    static func record(
        _ window: NSWindow, actions: FileTreeActionsViewModel, for span: Duration = SheetTimeline.span
    ) async -> [String] {
        let clock = ContinuousClock()
        let start = clock.now
        var lines: [String] = []
        var last = ""
        while clock.now - start < span {
            let state = describe(window, actions: actions)
            if state != last {
                let elapsed = (clock.now - start).components
                lines.append("\(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000)ms \(state)")
                last = state
            }
            do {
                try await Task.sleep(for: Poll.interval)
            } catch {
                break // Cancelled: the lines so far.
            }
        }
        return lines
    }

    static func describe(_ window: NSWindow, actions: FileTreeActionsViewModel) -> String {
        let prompt = actions.namePrompt == nil ? "no-prompt" : "prompt"
        let sheet = window.attachedSheet == nil ? "no-sheet" : "sheet"
        let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
        return "\(prompt) \(sheet) \(responder)"
    }
}
