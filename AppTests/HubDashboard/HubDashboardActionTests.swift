import Foundation
@testable import Kite
import Testing

/// HUBV2: which actions a row and a decision card offer.
struct HubDashboardActionTests {
    private static let target = TerminalNotificationTarget(project: URL(filePath: "/tmp/p"), tab: UUID())

    private static func row(session: Bool, folder: Bool = true, problem: HubFileProblem? = nil) -> HubSupervisorRow {
        HubSupervisorRow(
            name: "p", folder: folder ? URL(filePath: "/tmp/p") : nil, state: session ? .idle : .notOpen, doing: nil,
            taskID: nil, taskTitle: nil, branch: nil, updated: nil, isDirect: false, problem: problem,
            session: session ? target : nil, decisions: ["Q?"]
        )
    }

    @Test func aLiveSupervisorJumpsOpensAndSends() {
        #expect(HubDashboardAction.actions(for: Self.row(session: true), onCard: false) == [.jump, .open, .send])
        #expect(HubDashboardAction.actions(for: Self.row(session: true), onCard: true) == [.answer, .jump, .open])
    }

    @Test func aSupervisorThatDoesNotRunStarts() {
        #expect(HubDashboardAction.actions(for: Self.row(session: false), onCard: false) == [.start, .open])
        #expect(HubDashboardAction.actions(for: Self.row(session: false), onCard: true) == [.answer, .start, .open])
    }

    @Test func noFolderNoStartNoOpen() {
        #expect(HubDashboardAction.actions(for: Self.row(session: false, folder: false), onCard: false).isEmpty)
        #expect(HubDashboardAction.actions(for: Self.row(session: false, problem: .folderMissing), onCard: false)
            .isEmpty)
    }
}
