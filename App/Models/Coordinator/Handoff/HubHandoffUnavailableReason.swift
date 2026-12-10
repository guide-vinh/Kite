import Foundation

/// Why Send to Coordinator… (G9) is disabled for a tab: `text` in full as the item's help, and `menuLine` as visible
/// text under the item in the context menus, short enough that the menu keeps a normal width
/// (`Limits.handoffMenuLineMaxCharacters`). Pure (`HubHandoffUnavailableReasonTests`).
enum HubHandoffUnavailableReason: Sendable, Equatable, CaseIterable {
    /// Settings → General has no coordinator folder (none chosen and Window → Coordinator never opened).
    case noHubFolder
    /// The hub folder's path holds a character Kite cannot type (`ShellWord.quoted`).
    case hubPathCannotBeTyped
    /// No AI agent runs in the tab now (or there is no such tab).
    case noAgent
    /// The tab is the coordinator's own.
    case coordinatorTab

    /// The first reason that applies, in this order; `nil` when the tab can be sent.
    static func reason(hubFolderPath: String, hasAgent: Bool, isCoordinatorTab: Bool) -> Self? {
        if hubFolderPath.isEmpty {
            return .noHubFolder
        }
        if !HubHandoffPointer.canName(filesIn: URL(filePath: hubFolderPath, directoryHint: .isDirectory)) {
            return .hubPathCannotBeTyped
        }
        if isCoordinatorTab {
            return .coordinatorTab
        }
        return hasAgent ? nil : .noAgent
    }

    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .noHubFolder:
            String(localized: "terminal.handoff.unavailable.noHub", table: "Terminal", bundle: bundle, locale: locale)
        case .hubPathCannotBeTyped:
            String(
                localized: "terminal.handoff.unavailable.hubPath", table: "Terminal", bundle: bundle, locale: locale
            )
        case .noAgent:
            String(
                localized: "terminal.handoff.unavailable.noAgent", table: "Terminal", bundle: bundle, locale: locale
            )
        case .coordinatorTab:
            String(
                localized: "terminal.handoff.unavailable.coordinator", table: "Terminal", bundle: bundle,
                locale: locale
            )
        }
    }

    /// The reason as the context menu's line under the item: a short form where `text` is long, `text` otherwise.
    func menuLine(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .noHubFolder:
            String(
                localized: "terminal.handoff.unavailable.noHub.menu", table: "Terminal", bundle: bundle, locale: locale
            )
        case .hubPathCannotBeTyped:
            String(
                localized: "terminal.handoff.unavailable.hubPath.menu", table: "Terminal", bundle: bundle,
                locale: locale
            )
        case .noAgent, .coordinatorTab:
            text(bundle: bundle, locale: locale)
        }
    }
}
