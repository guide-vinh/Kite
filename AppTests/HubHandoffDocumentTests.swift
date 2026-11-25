import CoreKit
import Foundation
@testable import Kite
import Testing

/// G9: the handoff file's text (`HubHandoffDocument`): facts only, unknown facts left out, every path a JSON string
/// (spaces, unicode, quotes, newlines and control characters cannot break a line), the list capped, the note last.
struct HubHandoffDocumentTests {
    private static let created = Date(timeIntervalSince1970: 1_795_000_000) // 2026-11-18T11:06:40Z.
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let target = TerminalNotificationTarget(
        project: URL(filePath: "/Users/sample/Dự án \"harbor\"", directoryHint: .isDirectory), tab: UUID()
    )

    private func session(
        branch: String? = "feature/đẹp",
        resumeID: String? = Self.id,
        state: MenuBarSessionState = .needsYou(reason: .permission),
        context: Int? = 62
    ) -> HubHandoffSession {
        HubHandoffSession(
            target: Self.target, project: Self.target.project, branch: branch, agent: .claude, resumeID: resumeID,
            state: state, contextPercent: context
        )
    }

    @Test func theFactsComeInAFixedOrder() {
        let text = HubHandoffDocument.text(session: session(), changes: .notTracked, note: "", created: Self.created)
        #expect(text == """
        # Kite handoff

        - Created: 2026-11-18T11:06:40Z
        - Project: "/Users/sample/Dự án \\"harbor\\""
        - Branch: "feature/đẹp"
        - Agent: Claude Code
        - Resume id: \(Self.id)
        - State: Needs you
        - Waiting for: permission
        - Context: 62%

        """)
    }

    @Test func unknownFactsAreLeftOut() {
        let text = HubHandoffDocument.text(
            session: session(branch: nil, resumeID: nil, state: .working(progress: nil), context: nil),
            changes: .notTracked, note: "  ", created: Self.created
        )
        #expect(text.contains("- Branch: none (not a git repository)"))
        #expect(text.contains("- State: Working"))
        #expect(!text.contains("Resume id"))
        #expect(!text.contains("Waiting for"))
        #expect(!text.contains("Context"))
        #expect(!text.contains(HubHandoffDocument.noteHeading), "a blank note leaves its section out")
        #expect(!text.contains(HubHandoffDocument.changesHeading))
    }

    @Test func anIDThatIsNotAUUIDIsDropped() {
        let text = HubHandoffDocument.text(
            session: session(resumeID: "abc; rm -rf ~"), changes: .notTracked, note: "", created: Self.created
        )
        #expect(!text.contains("Resume id"))
    }

    @Test func pathsWithSpacesUnicodeQuotesAndNewlinesStayOnOneLine() {
        let changes: [GitSessionChange] = [
            GitSessionChange(path: GitRepositoryPath("Sources/My File.swift"), kind: .modified),
            GitSessionChange(path: GitRepositoryPath("Tài liệu/ghi chú.md"), kind: .added),
            GitSessionChange(path: GitRepositoryPath("say \"hi\"\nnext\tline\u{7}.txt"), kind: .deleted),
            GitSessionChange(
                path: GitRepositoryPath("new\\name.txt"), originalPath: GitRepositoryPath("old name.txt"),
                kind: .renamed
            ),
        ]
        let text = HubHandoffDocument.text(
            session: session(), changes: .listed(changes), note: "", created: Self.created
        )
        let lines = text.components(separatedBy: "\n")
        #expect(lines.contains(HubHandoffDocument.changesHeading))
        let listed = Array(lines.drop { $0 != HubHandoffDocument.changesHeading }.dropFirst(2).prefix(4))
        #expect(listed == [
            "- M \"Sources/My File.swift\"",
            "- A \"Tài liệu/ghi chú.md\"",
            "- D \"say \\\"hi\\\"\\nnext\\tline\\u0007.txt\"",
            "- R \"old name.txt\" -> \"new\\\\name.txt\"",
        ])
    }

    @Test func aLongListIsCappedWithACount() {
        let count = Limits.hubHandoffListedFiles + 3
        let changes = (1 ... count).map { GitSessionChange(path: GitRepositoryPath("f\($0).txt"), kind: .modified) }
        let text = HubHandoffDocument.text(
            session: session(), changes: .listed(changes), note: "", created: Self.created
        )
        #expect(text.components(separatedBy: "\n").filter { $0.hasPrefix("- M ") }.count == Limits
            .hubHandoffListedFiles)
        #expect(text.contains("- … and 3 more"))
    }

    @Test func anEmptyOrUnreadableListSaysSo() {
        let none = HubHandoffDocument.text(session: session(), changes: .listed([]), note: "", created: Self.created)
        #expect(none.contains("\(HubHandoffDocument.changesHeading)\n\nNone."))
        let failed = HubHandoffDocument.text(session: session(), changes: .unreadable, note: "", created: Self.created)
        #expect(failed.contains("Kite could not read the list."))
    }

    @Test func theNoteComesLastTrimmed() {
        let text = HubHandoffDocument.text(
            session: session(), changes: .listed([]), note: "\n  Ship it after review.\nThanks  \n",
            created: Self.created
        )
        #expect(text.hasSuffix("\(HubHandoffDocument.noteHeading)\n\nShip it after review.\nThanks\n"))
    }

    @Test func aCodexSessionAtRest() {
        let row = HubHandoffSession(
            target: Self.target, project: Self.target.project, branch: nil, agent: .codex, resumeID: nil,
            state: .idle, contextPercent: nil
        )
        #expect(row.contextPercent == nil)
        let text = HubHandoffDocument.text(session: row, changes: .notTracked, note: "", created: Self.created)
        #expect(text.contains("- Agent: Codex"))
        #expect(text.contains("- State: Idle"))
    }
}
