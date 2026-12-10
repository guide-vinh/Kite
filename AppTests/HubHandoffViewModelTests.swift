import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G9, `HubHandoffViewModel` over fakes: the disabled reasons, the sheet fixing the file and the line, Cancel writing
/// nothing, Send writing once (never over a file), then opening the coordinator and typing the line, and every error
/// in a banner.
@MainActor
struct HubHandoffViewModelTests {
    private static let project = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let hub = URL(filePath: "/Developer/Kite Hub", directoryHint: .isDirectory)
    private static let created = Date(timeIntervalSince1970: 1_795_000_000)
    private static let target = TerminalNotificationTarget(project: project, tab: UUID())

    /// What the fakes saw.
    @MainActor
    final class Recorder {
        var hubPath = HubHandoffViewModelTests.hub.path(percentEncoded: false)
        var hasAgent = true
        var isCoordinator = false
        var inspector = FakeCoordinatorHubFolderInspector()
        var changes: HubHandoffChanges = .listed([GitSessionChange(path: GitRepositoryPath("a b.swift"), kind: .added)])
        var typedResult = true
        var revealed: [TerminalNotificationTarget] = []
        var opened: [URL] = []
        var typed: [(URL, String)] = []
        var reports: [(URL, HubHandoffError?)] = []
        /// Projects that have a window (the banner can show).
        var windows: Set<URL> = [HubHandoffViewModelTests.project, HubHandoffViewModelTests.hub]
        let writer = FakeHubHandoffWriter()
    }

    private func make(_ recorder: Recorder) -> HubHandoffViewModel {
        HubHandoffViewModel(.init(
            hubFolderPath: { recorder.hubPath },
            inspector: recorder.inspector,
            hasAgent: { _ in recorder.hasAgent },
            isCoordinatorTab: { _ in recorder.isCoordinator },
            session: { target in
                recorder.hasAgent ? HubHandoffSession(
                    target: target, project: target.project, branch: "main", agent: .claude, resumeID: nil,
                    state: .idle, contextPercent: 40
                ) : nil
            },
            changes: { _ in recorder.changes },
            writer: recorder.writer,
            reveal: { recorder.revealed.append($0) },
            openCoordinator: { recorder.opened.append($0) },
            typePointer: { hub, line in
                recorder.typed.append((hub, line))
                return recorder.typedResult
            },
            report: { project, error in
                guard recorder.windows.contains(project) else {
                    return false
                }
                recorder.reports.append((project, error as? HubHandoffError))
                return true
            },
            now: { Self.created },
            logger: Logger(subsystem: "kite.tests", category: "HubHandoff")
        ))
    }

    @Test func theReasonsFollowTheTabAndTheStoredFolder() {
        let recorder = Recorder()
        recorder.hubPath = ""
        let handoff = make(recorder)
        #expect(handoff.unavailableReason(for: Self.target) == .noHubFolder)
        #expect(handoff.unavailableReason(for: nil) == .noAgent)
        recorder.hubPath = Self.hub.path(percentEncoded: false)
        #expect(handoff.unavailableReason(for: Self.target) == .noHubFolder, "not read again until refreshed")
        handoff.refreshHubFolder()
        #expect(handoff.unavailableReason(for: Self.target) == nil)
        recorder.isCoordinator = true
        #expect(handoff.unavailableReason(for: Self.target) == .coordinatorTab)
        recorder.isCoordinator = false
        recorder.hasAgent = false
        #expect(handoff.unavailableReason(for: Self.target) == .noAgent)
        #expect(handoff.menuEntry(for: Self.target).reason == HubHandoffUnavailableReason.noAgent.text())
        #expect(handoff.menuEntry(for: Self.target).menuLine == HubHandoffUnavailableReason.noAgent.menuLine())
        recorder.hubPath = ""
        handoff.refreshHubFolder()
        let entry = handoff.menuEntry(for: Self.target)
        #expect(entry.reason == HubHandoffUnavailableReason.noHubFolder.text())
        #expect(entry.menuLine == HubHandoffUnavailableReason.noHubFolder.menuLine())
    }

    @Test func beginShowsTheExactFileAndLine() async throws {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: true)
        let draft = try #require(handoff.draft)
        #expect(recorder.revealed == [Self.target])
        #expect(draft.file == HubHandoffFileName.folder(in: Self.hub).appending(path: "20261118T110640Z-harbor.md"))
        #expect(draft.line == HubHandoffPointer.line(file: draft.file))
        #expect(draft.line.contains("'/Developer/Kite Hub/handoffs/20261118T110640Z-harbor.md'"))
        #expect(draft.changes == recorder.changes)
        #expect(draft.canSend)
        #expect(draft.fileText.contains("- A \"a b.swift\""))
        draft.note = "Merge after review"
        #expect(draft.fileText.hasSuffix("## Note\n\nMerge after review\n"))
        #expect(recorder.writer.written.isEmpty, "nothing is written before Send")
    }

    @Test func cancelWritesAndTypesNothing() async {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        #expect(handoff.draft != nil)
        handoff.cancel()
        #expect(handoff.draft == nil)
        await handoff.send() // No sheet: nothing.
        #expect(recorder.writer.written.isEmpty)
        #expect(recorder.opened.isEmpty)
        #expect(recorder.typed.isEmpty)
        #expect(recorder.revealed.isEmpty)
    }

    @Test func sendWritesOpensTheCoordinatorAndTypesTheLine() async throws {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        let draft = try #require(handoff.draft)
        draft.note = "ghi chú"
        let text = draft.fileText
        await handoff.send()
        #expect(handoff.draft == nil)
        #expect(recorder.writer.written == [draft.file: text])
        #expect(recorder.opened == [Self.project], "errors of the launch go to the tab's window")
        #expect(recorder.typed.map(\.0) == [Self.hub])
        #expect(recorder.typed.map(\.1) == [draft.line])
        #expect(recorder.reports.isEmpty)
    }

    @Test func aFileThatAppearedIsKeptAndNothingIsTyped() async throws {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        let draft = try #require(handoff.draft)
        recorder.writer.place("theirs", at: draft.file)
        await handoff.send()
        #expect(recorder.writer.written[draft.file] == "theirs")
        #expect(recorder.opened.isEmpty)
        #expect(recorder.typed.isEmpty)
        #expect(recorder.reports.map(\.1) == [.fileExists(path: draft.file.path(percentEncoded: false))])
        #expect(recorder.reports.map(\.0) == [Self.project])
    }

    @Test func aWriteErrorGoesToTheBanner() async {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        let error = HubHandoffError.writeFailed(path: "/x", reason: "disk full")
        recorder.writer.failWrites(with: error)
        await handoff.send()
        #expect(recorder.reports.map(\.1) == [error])
        #expect(recorder.typed.isEmpty)
    }

    @Test func aLineNotTypedInTimeIsSaidInTheHubBanner() async throws {
        let recorder = Recorder()
        recorder.typedResult = false
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        let file = try #require(handoff.draft?.file)
        await handoff.send()
        #expect(recorder.reports.map(\.0) == [Self.hub])
        #expect(recorder.reports.map(\.1) == [.notTyped(path: file.path(percentEncoded: false))])
        recorder.windows = [Self.project]
        await handoff.begin(Self.target, reveal: false)
        await handoff.send()
        #expect(recorder.reports.last?.0 == Self.project, "no hub window: the tab's window says it")
    }

    @Test(arguments: [CoordinatorHubFolderState.missing, .projectNotHub])
    func aHubThatIsGoneOrAProjectIsReported(state: CoordinatorHubFolderState) async {
        let recorder = Recorder()
        recorder.inspector = FakeCoordinatorHubFolderInspector(fallback: state)
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        #expect(handoff.draft == nil)
        #expect(recorder.reports.map(\.1) == [.hubNotReady(path: Self.hub.path(percentEncoded: false))])
        #expect(recorder.writer.written.isEmpty)
    }

    @Test func aDisabledTabOpensNoSheet() async {
        let recorder = Recorder()
        recorder.isCoordinator = true
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: true)
        #expect(handoff.draft == nil)
        #expect(recorder.revealed.isEmpty)
        #expect(recorder.reports.isEmpty)
    }

    @Test func sendWaitsForTheChangedFilesAndActsOnce() async throws {
        let recorder = Recorder()
        let handoff = make(recorder)
        await handoff.begin(Self.target, reveal: false)
        let draft = try #require(handoff.draft)
        draft.changes = .loading
        #expect(!draft.canSend)
        await handoff.send()
        #expect(recorder.writer.written.isEmpty, "Send is disabled while the list is read")
        draft.changes = .notTracked
        draft.isSending = true
        await handoff.send()
        #expect(recorder.writer.written.isEmpty, "a second click while sending does nothing")
    }
}
