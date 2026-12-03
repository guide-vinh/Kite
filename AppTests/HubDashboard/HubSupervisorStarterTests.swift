import Foundation
@testable import Kite
import Testing

/// HUBV2: Start Supervisor opens the project, then starts New AI Session there at once or when its workspace is made.
@MainActor
struct HubSupervisorStarterTests {
    private let calls = CallRecorder<String>()
    private let folder = URL(filePath: "/tmp/kite-tests/code/orchard", directoryHint: .isDirectory)

    private func starter(opens: Bool = true, hasWorkspace: Bool) -> HubSupervisorStarter {
        let calls = calls
        return HubSupervisorStarter(.init(
            open: { opens ? $0 : nil },
            place: { calls.record("place \($0.lastPathComponent)") },
            startSession: { url in
                calls.record("start \(url.lastPathComponent) \(hasWorkspace)")
                return hasWorkspace
            }
        ))
    }

    @Test func anOpenProjectStartsAtOnce() async {
        let starter = starter(hasWorkspace: true)
        await starter.start(folder)
        #expect(calls.values == ["place orchard", "start orchard true"])
        #expect(starter.pending.isEmpty)
    }

    @Test func aNewWindowStartsWhenItsWorkspaceIsMade() async {
        let starter = starter(hasWorkspace: false)
        await starter.start(folder)
        #expect(starter.pending == [folder])
        starter.workspaceCreated(URL(filePath: "/tmp/kite-tests/other"))
        #expect(starter.pending == [folder])
        starter.workspaceCreated(folder)
        #expect(starter.pending.isEmpty)
        #expect(calls.values == ["place orchard", "start orchard false", "start orchard false"])
    }

    @Test func aFolderThatDoesNotOpenStartsNothing() async {
        let starter = starter(opens: false, hasWorkspace: true)
        await starter.start(folder)
        #expect(calls.values.isEmpty)
    }
}
