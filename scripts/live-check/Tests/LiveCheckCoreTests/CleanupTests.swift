import Foundation
import LiveCheckCore
import Testing

struct CleanupPathPolicyTests {
    let policy = CleanupPathPolicy(identity: CopyIdentity())

    @Test(arguments: [
        "/h/Library/Preferences/com.kite.app.agentcheck.plist",
        "/h/Library/Saved Application State/com.kite.app.agentcheck.savedState",
        "/h/Library/Caches/com.kite.app.agentcheck",
        "/root/build/live-check/agent/KiteAgentCheck.app",
        "com.kite.app.agentcheck",
    ])
    func copysPathsAreAllowed(path: String) {
        #expect(policy.isAllowed(path))
    }

    @Test(arguments: [
        "/h/Library/Preferences/com.kite.app.plist",
        "/h/Library/Saved Application State/com.kite.app.savedState",
        "/h/Library/Caches/com.kite.app",
        "com.kite.app",
        "/h/com.kite.app/com.kite.app.agentcheck.plist",
    ])
    func usersPathsAreRefused(path: String) {
        #expect(throws: CleanupPathError.protectedIdentifier(path)) { try policy.validate(path) }
    }

    @Test(arguments: ["/h/Library/Caches", "/root/build/release/Kite.app", "/", "/h/Library/Preferences/other.plist"])
    func unrelatedPathsAreRefused(path: String) {
        #expect(!policy.isAllowed(path))
    }
}

struct CleanupPlanTests {
    let home = URL(fileURLWithPath: "/h", isDirectory: true)

    @Test func targetsAreDerivedFromTheIdentity() throws {
        let plan = CleanupPlan(identity: CopyIdentity(), home: home)
        let caches = home.appendingPathComponent("Library/Caches", isDirectory: true)
        let listings = [caches: ["com.kite.app", "com.kite.app.agentcheck", "com.kite.app.agentcheck.helper",
                                 "com.kite.app.agentcheckx", "com.apple.x"]]
        let targets = try plan.targets(listings: listings).map(\.path)
        #expect(targets == [
            "/h/Library/Preferences/com.kite.app.agentcheck.plist",
            "/h/Library/Saved Application State/com.kite.app.agentcheck.savedState",
            "/h/Library/Caches/com.kite.app.agentcheck",
            "/h/Library/Caches/com.kite.app.agentcheck.helper",
        ])
        #expect(CleanupPlan.prefixFolders == ["Application Support", "Caches", "HTTPStorages"])
    }
}

struct AgentPathsTests {
    let paths = AgentPaths(
        root: URL(fileURLWithPath: "/repo", isDirectory: true),
        identity: CopyIdentity(),
        agentBase: URL(fileURLWithPath: "/repo/build/live-check", isDirectory: true)
    )

    @Test func layout() {
        #expect(paths.agentFolder.path == "/repo/build/live-check/agent")
        #expect(paths.copyApp.path == "/repo/build/live-check/agent/KiteAgentCheck.app")
        #expect(paths.copyExecutable.path
            == "/repo/build/live-check/agent/KiteAgentCheck.app/Contents/MacOS/KiteAgentCheck")
        #expect(paths.fixtures.path == "/repo/build/live-check/agent/fixtures")
        #expect(paths.evidenceRoot.path == "/repo/build/evidence/LC2")
        #expect(paths.evidenceRoot(round: "LC1").path == "/repo/build/evidence/LC1")
        #expect(paths.heavyLockOwner.path == "/repo/build/heavy.lock/owner")
    }

    @Test func insideAgentFolderIsStrict() {
        #expect(paths.isInsideAgentFolder(paths.fixtures))
        #expect(!paths.isInsideAgentFolder(paths.agentFolder))
        #expect(!paths.isInsideAgentFolder(URL(fileURLWithPath: "/repo/build/live-check/repos")))
        #expect(!paths.isInsideAgentFolder(URL(fileURLWithPath: "/repo/build/live-check/agent/../repos")))
        #expect(!paths.isInsideAgentFolder(URL(fileURLWithPath: "/repo/build/live-check/agentx/a")))
    }
}

struct CopyIdentityTests {
    @Test func namesAreTheBriefs() {
        let identity = CopyIdentity()
        #expect(identity.bundleID == "com.kite.app.agentcheck")
        #expect(identity.executableName == "KiteAgentCheck")
        #expect(identity.bundleName == "KiteAgentCheck")
        #expect(identity.displayName == "KiteAgentCheck")
        #expect(identity.appFolderName == "KiteAgentCheck.app")
        #expect(identity.bundleID != identity.protectedBundleID)
        #expect(identity.isCopy(bundleID: "com.kite.app.agentcheck"))
        #expect(!identity.isCopy(bundleID: "com.kite.app"))
        #expect(!identity.isCopy(bundleID: nil))
    }
}
