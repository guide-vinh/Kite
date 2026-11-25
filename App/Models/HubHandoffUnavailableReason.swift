import Foundation

/// Why Send to Coordinator… (G9) is disabled for a tab, shown as visible text beside the item (the context menus) and
/// as the menu item's help. Pure (`HubHandoffUnavailableReasonTests`).
enum HubHandoffUnavailableReason: Sendable, Equatable {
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
}
