import Foundation
import LiveCheckCore
import Testing

/// LC6: the copy, its fixtures and what it opens never lie in Documents, Desktop or Downloads.
struct ProtectedFolderTests {
    private let home = URL(fileURLWithPath: "/Users/sample", isDirectory: true)
    private var folders: ProtectedFolders {
        ProtectedFolders(folders: ["Documents", "Desktop", "Downloads"].map {
            home.appendingPathComponent($0, isDirectory: true)
        })
    }

    @Test func insideAProtectedFolderIsRefused() {
        let guarded = ProtectedFolderGuard(folders: folders)
        let copy = home.appendingPathComponent("Documents/code/kite/build/live-check/agent/KiteAgentCheck.app")
        #expect(throws: ProtectedFolderRefusal.self) { try guarded.require(copy, role: "copy") }
        #expect(folders.contains(home.appendingPathComponent("Desktop", isDirectory: true)))
        #expect(folders.contains(home.appendingPathComponent("Downloads/fixtures/in-sync")))
    }

    @Test func dotDotTricksAreResolved() {
        #expect(folders.contains(home.appendingPathComponent("Library/../Documents/fixtures")))
        #expect(!folders.contains(home.appendingPathComponent("Documents/../Library/Caches")))
    }

    @Test func similarNamesAndOtherFoldersPass() throws {
        #expect(!folders.contains(home.appendingPathComponent("Documents2/fixtures")))
        #expect(!folders.contains(home.appendingPathComponent("Library/Caches/com.kite.app.agentcheck")))
        let temp = URL(fileURLWithPath: "/private/var/folders/x/T/a")
        try ProtectedFolderGuard(folders: folders).require(temp, role: "fixture")
    }

    @Test func theRefusalNamesTheFolder() {
        let refusal = ProtectedFolderRefusal(
            role: "fixture", path: "/Users/sample/Desktop/a", folder: "/Users/sample/Desktop"
        )
        #expect(refusal.errorDescription?.contains("privacy-protected folder /Users/sample/Desktop") == true)
    }

    /// The default agent folder is in the system temp folder, outside every protected folder of this account.
    @Test func theDefaultAgentFolderIsNotProtected() {
        let identity = CopyIdentity()
        let base = AgentPaths.defaultAgentBase(identity: identity)
        #expect(base.lastPathComponent == identity.bundleID)
        #expect(base.path.hasPrefix(FileManager.default.temporaryDirectory.standardizedFileURL.path))
        #expect(!ProtectedFolders.current().contains(base))
    }
}
