import Foundation
@testable import Kite
import Testing

/// HUBV2: Start Supervisor opens the project, then starts New AI Session there at once or when its workspace is made,
/// with the session name and agent `projects.md` lists.
@MainActor
struct HubSupervisorStarterTests {
    private let calls = CallRecorder<String>()
    private let folder = URL(filePath: "/tmp/kite-tests/code/orchard", directoryHint: .isDirectory)
    private var launch: HubSupervisorLaunch {
        HubSupervisorLaunch(folder: folder, sessionName: "orchard-sup", agent: .codex)
    }

    private func starter(opens: Bool = true, hasWorkspace: Bool) -> HubSupervisorStarter {
        let calls = calls
        return HubSupervisorStarter(.init(
            open: { opens ? $0 : nil },
            place: { calls.record("place \($0.lastPathComponent)") },
            startSession: { url, launch in
                let agent = launch.agent?.rawValue ?? "-"
                calls.record("start \(url.lastPathComponent) \(launch.sessionName ?? "-") \(agent) \(hasWorkspace)")
                return hasWorkspace
            }
        ))
    }

    @Test func anOpenProjectStartsAtOnce() async {
        let starter = starter(hasWorkspace: true)
        await starter.start(launch)
        #expect(calls.values == ["place orchard", "start orchard orchard-sup codex true"])
        #expect(starter.pending.isEmpty)
    }

    @Test func aNewWindowStartsWhenItsWorkspaceIsMade() async {
        let starter = starter(hasWorkspace: false)
        await starter.start(launch)
        #expect(starter.pending == [folder: launch])
        starter.workspaceCreated(URL(filePath: "/tmp/kite-tests/other"))
        #expect(starter.pending == [folder: launch])
        starter.workspaceCreated(folder)
        #expect(starter.pending.isEmpty)
        #expect(calls.values == [
            "place orchard", "start orchard orchard-sup codex false", "start orchard orchard-sup codex false",
        ])
    }

    @Test func aFolderThatDoesNotOpenStartsNothing() async {
        let starter = starter(opens: false, hasWorkspace: true)
        await starter.start(launch)
        #expect(calls.values.isEmpty)
    }
}
