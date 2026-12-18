import AppKit
import CryptoKit
import Foundation
import LiveCheckCore

/// AR.sparkle (SPARKLEINSTALL, ADR 2026-12-05 local-feed-for-the-copy): a real Sparkle install in the copy from a feed
/// the harness serves on 127.0.0.1 (`LoopbackFeedServer`; Sparkle refuses `file` URLs). While the copy is quit, its
/// Info.plist gets the feed, a throwaway EdDSA public key (CryptoKit, made in memory for this driver, never written
/// anywhere; the real release key and the keychain are never used) and the fixture shell as `LSEnvironment`, then the
/// copy is signed again (ad hoc) and registered. The update is the copy itself with the next build, signed ad hoc,
/// zipped with `ditto` and signed with the throwaway key. Everything is under the agent folder; `restoreCopy` takes the
/// keys out again.
@MainActor
struct SparkleInstallDriver {
    let relaunch: UpdateRelaunchDriver
    let feed: SparkleLocalFeed
    let server: LoopbackFeedServer
    private let key = Curve25519.Signing.PrivateKey()

    init(context: CheckContext) {
        relaunch = UpdateRelaunchDriver(context: context)
        feed = SparkleLocalFeed(
            agentFolder: context.paths.agentFolder,
            appFolderName: context.paths.identity.appFolderName
        )
        server = LoopbackFeedServer(folder: feed.folder)
    }

    var context: CheckContext {
        relaunch.context
    }

    /// The copy must be quit: writes the feed, the public key and `LSEnvironment` into its Info.plist, signs it again,
    /// registers it with Launch Services, and seeds the copy's own domain with what the harness's launch arguments
    /// otherwise give (English UI, Terms accepted): Sparkle's relaunch passes no arguments.
    func prepareCopy() async throws {
        try requireQuitCopy()
        try FileManager.default.createDirectory(at: feed.folder, withIntermediateDirectories: true)
        try await server.start(
            folder: feed.folder,
            python: context.tools.tool("python3"),
            timeout: Timing.sparkleWindowWait
        )
        guard let appcastURL = server.url(feed.appcast.lastPathComponent) else {
            throw HarnessError.launchFailed("no loopback URL for the appcast")
        }
        let plist = context.paths.copyInfoPlist.path
        let screen = try ScreenReader.copyArguments()
        let shell = SparkleLocalFeed.launchEnvironment(
            shell: relaunch.fixture.shellWrapper, screenArguments: screen.arguments
        )
        let environment = try String(decoding: JSONSerialization.data(withJSONObject: shell), as: UTF8.self)
        try await plutil(["-replace", SparkleLocalFeed.InfoKey.feedURL, "-string", appcastURL.absoluteString, plist])
        try await plutil(["-replace", SparkleLocalFeed.InfoKey.publicEDKey, "-string", publicKey, plist])
        try await plutil(["-replace", SparkleLocalFeed.InfoKey.launchEnvironment, "-json", environment, plist])
        try await sign(context.paths.copyApp)
        try await register(context.paths.copyApp)
        try await writeDefaults(["AppleLanguages", "-array", "en"])
        let terms = Data(String(TermsPreAcceptance.acceptedVersion).utf8).map { String(format: "%02x", $0) }.joined()
        try await writeDefaults([TermsPreAcceptance.key, "-data", terms])
        context
            .log(
                "copy prepared for a local Sparkle install: feed \(appcastURL.absoluteString), fixture shell, \(screen.note)"
            )
    }

    /// Safety before anything is installed: launches the prepared copy through Launch Services as Sparkle's relaunch
    /// does (no harness environment, no arguments, hidden, not activated), reads the `shellVariable` it was started
    /// with (the copy's Debug build takes it as `SHELL`, `LiveCheckShellPolicy`) and quits it. Throws unless it is the
    /// fixture shell: otherwise the relaunched copy's tabs could reach the real claude. No marker exists then, so that
    /// launch types nothing.
    func requireFixtureShellFromLaunchServices() async throws -> String {
        try requireQuitCopy()
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        configuration.hides = true
        configuration.addsToRecentItems = false
        let app = try await NSWorkspace.shared.openApplication(at: context.paths.copyApp, configuration: configuration)
        let pid = app.processIdentifier
        let shell = ProcessEnvironmentReader.value(SparkleLocalFeed.shellVariable, pid: pid)
        guard try await quitProbe(app) else {
            throw HarnessError.quitFailed("the Launch Services probe pid \(pid) is still running")
        }
        let wanted = relaunch.fixture.shellWrapper.path
        guard shell == wanted else {
            throw HarnessError.safetyRefusal(
                "a Launch Services launch of the copy has \(SparkleLocalFeed.shellVariable) \(shell ?? "unset"), not \(wanted)"
            )
        }
        context.log("Launch Services launch of the copy: \(SparkleLocalFeed.shellVariable) is the fixture shell")
        return shell ?? ""
    }

    /// Stages the copy as build `next`, archives and signs it, and writes the appcast. Returns the archive's size.
    @discardableResult
    func publishUpdate(build next: String) async throws -> Int {
        try requireQuitCopy()
        let manager = FileManager.default
        if manager.fileExists(atPath: feed.staging.path) {
            try manager.removeItem(at: feed.staging)
        }
        try manager.createDirectory(at: feed.staging, withIntermediateDirectories: true)
        try await run("ditto", [context.paths.copyApp.path, feed.stagedApp.path])
        let staged = feed.stagedApp.appending(path: "Contents/Info.plist").path
        try await plutil(["-replace", SparkleLocalFeed.InfoKey.bundleVersion, "-string", next, staged])
        try await sign(feed.stagedApp)
        let archive = feed.archive(build: next)
        if manager.fileExists(atPath: archive.path) {
            try manager.removeItem(at: archive)
        }
        try await run("ditto", ["-c", "-k", "--sequesterRsrc", "--keepParent", feed.stagedApp.path, archive.path])
        try manager.removeItem(at: feed.staging) // Only the archive is the update; no second copy stays on disk.
        let data = try Data(contentsOf: archive)
        guard let archiveURL = server.url(archive.lastPathComponent) else {
            throw HarnessError.launchFailed("no loopback URL for the update")
        }
        let signature = try key.signature(for: data).base64EncodedString()
        let info = PlistReader.dictionary(at: context.paths.copyInfoPlist) ?? [:]
        let text = SparkleLocalFeed.appcastText(
            title: context.paths.identity.executableName, build: next,
            shortVersion: info[SparkleLocalFeed.InfoKey.shortVersion] as? String ?? next, archive: archiveURL,
            length: data.count, signature: signature,
            minimumSystemVersion: info["LSMinimumSystemVersion"] as? String ?? "14.0"
        )
        try Data(text.utf8).write(to: feed.appcast, options: .atomic)
        context.log("update \(next) published: \(archive.lastPathComponent), \(data.count) bytes, EdDSA signed")
        return data.count
    }

    /// The copy's process started after `oldPID` quit (Sparkle's relaunch through Launch Services), or nil in time.
    func waitForRelaunchedCopy(after oldPID: pid_t) async throws -> pid_t? {
        var found: pid_t?
        let copy = context.paths.copyApp.standardizedFileURL.path
        _ = try await Waiter.until(timeout: Timing.sparkleRelaunchWait) {
            found = NSWorkspace.shared.runningApplications.first { app in
                app.bundleIdentifier == context.identity.bundleID && app.processIdentifier != oldPID
                    && !app.isTerminated && app.bundleURL?.standardizedFileURL.path == copy
            }?.processIdentifier
            return found != nil
        }
        return found
    }

    /// Clicks Sparkle's button `title` once it shows (the hook answers "no such button" until then). The copy's
    /// windows are logged when the button never shows or the hook does not answer (a modal alert of Sparkle's).
    func press(_ title: String) async throws -> Bool {
        var lastError: String?
        let pressed = try await Waiter.until(timeout: Timing.sparkleWindowWait) {
            do {
                let reply = try await context.gate.pressWindowButtonThroughHook(title)
                if !reply.isDone {
                    try await Waiter.pause(Timing.sparkleButtonRetry)
                }
                return reply.isDone
            } catch {
                lastError = error.localizedDescription
                return false
            }
        }
        if !pressed {
            context.log("\(title) not pressed (\(lastError ?? "never shown")); copy windows: \(windowsText())")
        }
        return pressed
    }

    /// Every copy window's title and texts, for the log (Sparkle's windows and alerts are the copy's own).
    func windowsText() -> String {
        relaunch.workspace.app.windows.map { window in
            "[\(window.title ?? "?") (\(window.subrole ?? "-")): "
                + TerminalAX.texts(under: window).prefix(Self.loggedTexts).joined(separator: " | ") + "]"
        }.joined(separator: " ")
    }

    private static let loggedTexts = 12

    /// The copy must be quit: the feed, the key and `LSEnvironment` out of its Info.plist, the build back to `build`
    /// (when known), signed again and registered; the feed folder and the seeded defaults removed. Logs, never throws.
    func restoreCopy(build: String?) async {
        server.stop()
        let served = server.requests()
        context.log("loopback feed served \(served.count) request(s): \(served.joined(separator: " | "))")
        do {
            try requireQuitCopy()
            let plist = context.paths.copyInfoPlist.path
            for key in [SparkleLocalFeed.InfoKey.feedURL, SparkleLocalFeed.InfoKey.publicEDKey,
                        SparkleLocalFeed.InfoKey.launchEnvironment]
            {
                _ = try await context.tools.shell.run(context.tools.tool("plutil"), ["-remove", key, plist])
            }
            if let build {
                try await plutil(["-replace", SparkleLocalFeed.InfoKey.bundleVersion, "-string", build, plist])
            }
            try await sign(context.paths.copyApp)
            try await register(context.paths.copyApp)
            if FileManager.default.fileExists(atPath: feed.folder.path) {
                try FileManager.default.removeItem(at: feed.folder)
            }
            await relaunch.t43.deletePref("AppleLanguages")
            await relaunch.t43.deletePref(TermsPreAcceptance.key)
            context.log("copy restored: no feed, no key, no LSEnvironment, build \(build ?? "as installed")")
        } catch {
            context.log("restoring the copy after the Sparkle install: \(error.localizedDescription)")
        }
    }

    // MARK: Private

    /// Quits the probe launch by the app object Launch Services returned (a PID lookup can miss an app still
    /// finishing its launch): it must be the copy; terminate, then force-terminate that same app when it stays.
    private func quitProbe(_ app: NSRunningApplication) async throws -> Bool {
        guard context.identity.isCopy(bundleID: app.bundleIdentifier) else {
            throw HarnessError.safetyRefusal("the probe launch is not the copy: \(app.bundleIdentifier ?? "?")")
        }
        _ = try await Waiter.until(timeout: Timing.launchTimeout) { app.isFinishedLaunching || app.isTerminated }
        app.terminate()
        if try await Waiter.until(timeout: Timing.updateRelaunchQuitWait, { app.isTerminated }) {
            context.log("probe pid \(app.processIdentifier) quit")
            return true
        }
        context.log("probe pid \(app.processIdentifier) did not quit; forceTerminate")
        app.forceTerminate()
        return try await Waiter.until(timeout: Timing.updateRelaunchQuitWait) { app.isTerminated }
    }

    private var publicKey: String {
        key.publicKey.rawRepresentation.base64EncodedString()
    }

    private func requireQuitCopy() throws {
        guard !context.copyIsAlive, context.paths.isInsideAgentFolder(context.paths.copyApp),
              feed.folder.path.hasPrefix(context.paths.agentFolder.path)
        else { throw HarnessError.safetyRefusal("the copy must be quit, inside the agent folder, for its feed") }
    }

    private func plutil(_ arguments: [String]) async throws {
        try await run("plutil", arguments)
    }

    private func sign(_ app: URL) async throws {
        try await run("codesign", ["-f", "-s", "-", app.path])
    }

    private func register(_ app: URL) async throws {
        guard let lsregister = context.tools.lsregister() else {
            throw HarnessError.toolMissing("lsregister")
        }
        _ = try await context.tools.shell.checked(lsregister, ["-f", app.path])
    }

    private func writeDefaults(_ arguments: [String]) async throws {
        let domain = context.identity.bundleID
        try CleanupPathPolicy(identity: context.identity).validate(domain)
        try await run("defaults", ["write", domain] + arguments)
    }

    private func run(_ tool: String, _ arguments: [String]) async throws {
        _ = try await context.tools.shell.checked(context.tools.tool(tool), arguments)
    }
}
