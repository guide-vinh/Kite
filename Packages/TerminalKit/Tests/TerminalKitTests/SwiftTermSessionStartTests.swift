import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

@MainActor
struct SwiftTermSessionStartTests {
    private func expectNoProcess(_ session: SwiftTermSession) {
        #expect(session.terminalView.process?.shellPid == 0)
        #expect(session.terminalView.process?.running == false)
        #expect(session.state == .idle)
        #expect(session.exitStatus == nil)
    }

    @Test func missingShellThrowsNoUsableShellWithoutSpawning() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(
            TerminalTestSupport.isolatedConfiguration(directory: directory, shell: nil)
        )
        #expect(throws: TerminalError.noUsableShell) { try session.start() }
        expectNoProcess(session)
    }

    @Test func missingWorkingDirectoryThrowsWithoutSpawning() throws {
        let missing = FileManager.default.temporaryDirectory.appending(path: "TerminalKitTests-missing-\(UUID())")
        let session = try TerminalTestSupport.makeSession(
            TerminalTestSupport.isolatedConfiguration(directory: missing, shell: TerminalTestSupport.systemShell())
        )
        #expect(throws: TerminalError.workingDirectoryMissing(missing)) { try session.start() }
        expectNoProcess(session)
    }

    @Test func regularFileAsWorkingDirectoryThrowsWithoutSpawning() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let file = directory.appending(path: "regular-file")
        try Data().write(to: file)
        let session = try TerminalTestSupport.makeSession(
            TerminalTestSupport.isolatedConfiguration(directory: file, shell: TerminalTestSupport.systemShell())
        )
        #expect(throws: TerminalError.workingDirectoryMissing(file)) { try session.start() }
        expectNoProcess(session)
    }

    @Test func providerMakesSwiftTermSessionWithNSView() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let provider = SwiftTermSessionProvider(loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"))
        let session = try provider.makeSession(
            configuration: TerminalTestSupport.isolatedConfiguration(
                directory: directory,
                shell: TerminalTestSupport.systemShell()
            )
        )
        #expect(session is SwiftTermSession)
        #expect(session.view is NSView)
        #expect(session.title == "sh")
        #expect(session.exitStatus == nil)
    }
}
