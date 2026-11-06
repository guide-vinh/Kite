import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Title (OSC 2) and working directory (OSC 7) reach the session after a wake (T10 tests 4 and 5, hosted).
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionHostChangeTests {
    private static let title = "kite-title"

    @Test func titleIsSetAndAClearedTitleGoesBackToTheShellName() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        let shellName = try TerminalTestSupport.systemShell().lastPathComponent
        #expect(session.title == shellName)
        try await KiteSessionTestSupport.startAndWait(session)

        // Save the (still empty) title on the stack, then set one.
        KiteSessionTestSupport.type("printf '\\033[22t\\033]2;\(Self.title)\\007'", into: session)
        #expect(await ObservedChange.wait { session.title == Self.title })

        // An empty OSC 2 is ignored (TerminalCore TE-SEQ-28, the same as the SwiftTerm path): the title stays.
        KiteSessionTestSupport.type("printf '\\033]2;\\007'; echo empty-title-\"sent\"", into: session)
        #expect(try await KiteSessionTestSupport.waitForScreen("empty-title-sent", in: session))
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.title == Self.title)

        // Restoring the saved empty title clears it (`titleCleared`): back to the default title.
        KiteSessionTestSupport.type("printf '\\033[23t'", into: session)
        #expect(await ObservedChange.wait { session.title == shellName })
    }

    @Test(arguments: [true, false])
    func osc7SetsTheCurrentDirectory(withHostName: Bool) async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let reported = try TerminalTestSupport.physicalPath(of: directory)
        let host = withHostName ? (KiteLocalHostNames.current().first ?? "localhost") : ""
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        #expect(session.currentDirectory == nil)
        try await KiteSessionTestSupport.startAndWait(session)

        KiteSessionTestSupport.type("printf '\\033]7;file://\(host)\(reported)\\007'", into: session)
        let expected = URL(filePath: reported, directoryHint: .isDirectory)
        #expect(await ObservedChange.wait { session.currentDirectory == expected })
    }

    /// A report for another machine is not this Mac's directory: ignored.
    @Test func osc7FromAnotherHostIsIgnored() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        try await KiteSessionTestSupport.startAndWait(session)

        let otherHost = "kite-other-host-\(UUID().uuidString.prefix(8))"
        KiteSessionTestSupport.type("printf '\\033]7;file://\(otherHost)/tmp\\007'; echo osc7-\"sent\"", into: session)
        #expect(try await KiteSessionTestSupport.waitForScreen("osc7-sent", in: session))
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(session.currentDirectory == nil)
    }
}
