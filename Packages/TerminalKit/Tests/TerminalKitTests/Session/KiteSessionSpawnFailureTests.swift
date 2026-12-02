import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief T18 fix round 1, item 6 (SEC-06): the spawn-failure message names the working directory; a name holding
/// control characters is shown without them and cannot act as a sequence (here: set the title).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionSpawnFailureTests {
    /// A folder name holding `OSC 0 ; PWNED BEL`.
    private static let hostileName = "x\u{1B}]0;PWNED\u{07}"

    @Test func folderNameWithASequenceDoesNotChangeTheTitle() async throws {
        let parent = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: parent) } // test cleanup; failure is harmless
        let directory = parent.appending(path: Self.hostileName, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        var seams = KiteTerminalSeams.machineIndependent
        seams.launcher = { _, _, master throws(PTYError) in
            master.close()
            throw PTYError.callFailed(call: "chdir", code: ENOENT)
        }
        let session = try KiteSessionTestSupport.shellSession(in: directory, seams: seams)

        try session.start()
        #expect(await ObservedChange.wait { session.exitStatus != nil })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.engine.title.isEmpty)
        #expect(session.title != "PWNED")
        let screen = KiteSessionTestSupport.screenLines(of: session.gridView).joined()
        #expect(screen.contains("x]0;PWNED"), "\(screen)")
    }
}
