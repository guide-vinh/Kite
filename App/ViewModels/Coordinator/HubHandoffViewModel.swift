import Foundation
import Observation
import os

/// Send to Coordinator… (G9): hands an agent tab's work to the coordinator (agent tổng) without copy and paste. One
/// instance app-wide, owned by the composition root; the sheet shows in the window of the tab's project.
///
/// 1. `begin`: checks the tab and the hub folder, picks a free file name in `<hub>/handoffs/`, and shows the sheet with
///    the exact line to type and the file's text (the changed files are read meanwhile; Send waits for them).
/// 2. `send` (an explicit click): writes the file (never over an existing one), opens or focuses the coordinator
///    through Window → Coordinator's path, then types the line at its Claude Code prompt **without Return**, once
///    Claude Code runs there. Errors go to the banner.
/// 3. `cancel` (Esc): closes the sheet and writes nothing.
@MainActor
@Observable
final class HubHandoffViewModel {
    /// What the view model works with (fakes in tests).
    struct Dependencies {
        /// The stored hub folder (`AppSettings.aiCoordinatorFolder`); empty while none is set.
        var hubFolderPath: @MainActor () -> String
        var inspector: any CoordinatorHubFolderInspecting
        /// Whether an AI agent runs in the tab now (cheap: read for each menu).
        var hasAgent: @MainActor (TerminalNotificationTarget) -> Bool
        var isCoordinatorTab: @MainActor (TerminalNotificationTarget) -> Bool
        /// The tab's facts; `nil` when no agent runs there.
        var session: @MainActor (TerminalNotificationTarget) -> HubHandoffSession?
        /// The tab's session changes (G2); errors are reported by the closure.
        var changes: @MainActor (TerminalNotificationTarget) async -> HubHandoffChanges
        var writer: any HubHandoffWriting
        /// Brings the tab's window forward with the tab selected (the sessions board's rows).
        var reveal: @MainActor (TerminalNotificationTarget) -> Void
        /// Window → Coordinator's path; its errors go to the banner of the given project's window.
        var openCoordinator: @MainActor (_ errorsIn: URL) async -> Void
        /// Types the line in the hub's coordinator tab once Claude Code runs there; whether it did.
        var typePointer: @MainActor (_ hub: URL, _ line: String) async -> Bool
        /// Shows the error in the banner of the project's window; `false` when that project has no window.
        var report: @MainActor (_ project: URL, any Error) -> Bool
        var now: @MainActor () -> Date = { Date() }
        var logger: Logger
    }

    /// The sheet's content while it shows.
    private(set) var draft: HubHandoffDraft?
    /// The stored hub folder as last read (`refreshHubFolder()`): the menus' enabled state follows it.
    private(set) var hubFolderPath: String
    /// Set while `begin` checks the folder, so a second trigger meanwhile does nothing.
    private(set) var isPreparing = false
    @ObservationIgnored private let dependencies: Dependencies

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        hubFolderPath = dependencies.hubFolderPath()
    }

    /// Reads the stored hub folder again (Settings or Window → Coordinator stored one).
    func refreshHubFolder() {
        let path = dependencies.hubFolderPath()
        if path != hubFolderPath {
            hubFolderPath = path
        }
    }

    /// Why `target` cannot be sent; `nil` when it can. No tab: no agent.
    func unavailableReason(for target: TerminalNotificationTarget?) -> HubHandoffUnavailableReason? {
        guard let target else {
            return .noAgent
        }
        return HubHandoffUnavailableReason.reason(
            hubFolderPath: hubFolderPath, hasAgent: dependencies.hasAgent(target),
            isCoordinatorTab: dependencies.isCoordinatorTab(target)
        )
    }

    /// The menu item's state for `target`, to hand to a view.
    func menuEntry(
        for target: TerminalNotificationTarget?, reveal: Bool = false, bundle: Bundle = .main,
        locale: Locale = .current
    ) -> HubHandoffMenuEntry {
        let reason = unavailableReason(for: target)
        return HubHandoffMenuEntry(
            reason: reason?.text(bundle: bundle, locale: locale),
            menuLine: reason?.menuLine(bundle: bundle, locale: locale)
        ) { [weak self] in
            guard let target else { return }
            Task { await self?.begin(target, reveal: reveal) }
        }
    }

    /// Shows the sheet for `target` (`reveal`: its window forward first). Does nothing while it cannot be sent or a
    /// sheet shows; a hub folder that is gone or a project is reported, with nothing written.
    func begin(_ target: TerminalNotificationTarget, reveal: Bool) async {
        refreshHubFolder()
        guard draft == nil, !isPreparing, unavailableReason(for: target) == nil,
              let session = dependencies.session(target)
        else {
            return
        }
        isPreparing = true
        defer { isPreparing = false }
        if reveal {
            dependencies.reveal(target)
        }
        guard let draft = await makeDraft(session) else {
            return
        }
        self.draft = draft
        let changes = await dependencies.changes(target)
        draft.changes = changes
    }

    /// Esc or Cancel: the sheet closes; nothing is written or typed.
    func cancel() {
        draft = nil
    }

    /// Send: writes the file, opens the coordinator, types the line (no Return). Does nothing while Send is disabled.
    func send() async {
        guard let draft, draft.canSend else {
            return
        }
        draft.isSending = true
        do throws(HubHandoffError) {
            try await dependencies.writer.write(draft.fileText, to: draft.file)
        } catch {
            dependencies.logger.error("Handoff file not written")
            self.draft = nil
            _ = dependencies.report(draft.project, error)
            return
        }
        self.draft = nil
        await dependencies.openCoordinator(draft.project)
        guard await dependencies.typePointer(draft.hub, draft.line) else {
            let error = HubHandoffError.notTyped(path: draft.file.path(percentEncoded: false))
            if !dependencies.report(draft.hub, error) {
                _ = dependencies.report(draft.project, error)
            }
            return
        }
    }

    /// The sheet for `session`, its file name free now; `nil` after reporting why not.
    private func makeDraft(_ session: HubHandoffSession) async -> HubHandoffDraft? {
        let hub = URL(filePath: hubFolderPath, directoryHint: .isDirectory)
        let created = dependencies.now()
        do throws(HubHandoffError) {
            switch await dependencies.inspector.state(of: hub) {
            case .hub, .emptyCanBecomeHub:
                break
            case .projectNotHub, .missing:
                throw .hubNotReady(path: hubFolderPath)
            }
            let file = try await dependencies.writer.freeFile(
                in: hub, created: created, project: session.project.lastPathComponent
            )
            guard let line = HubHandoffPointer.line(file: file) else {
                throw .hubNotReady(path: hubFolderPath) // Unreachable: `canName` passed and the name is ASCII.
            }
            return HubHandoffDraft(session: session, hub: hub, file: file, line: line, created: created)
        } catch {
            _ = dependencies.report(session.project, error)
            return nil
        }
    }
}
