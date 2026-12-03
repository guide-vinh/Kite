import AppKit
import Foundation
import UX1CheckCore

/// One launch of the copy: started with the fixture login shell and fresh preferences, addressed by its recorded PID,
/// quit by that PID, its preferences, saved state and Application Support folder deleted afterwards.
@MainActor
final class CopySession {
    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    let copy: URL
    let app: NSRunningApplication
    var pid: Int32 {
        app.processIdentifier
    }

    private init(copy: URL, app: NSRunningApplication) {
        self.copy = copy
        self.app = app
    }

    /// Launch arguments: English UI (labels the finders look for), no state restore, no updater check; `extra` adds
    /// argument-domain settings for this launch only (never a defaults write).
    static func launch(
        copy: URL, project: URL, shellFolder: URL, extra: [String] = []
    ) throws(Failure) -> CopySession {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: BundleRename.copyBundleID).isEmpty else {
            throw Failure(description: "a \(BundleRename.copyBundleID) process already runs; not starting another")
        }
        removeCopyData()
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        config.activates = true
        config.addsToRecentItems = false
        config.arguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-ApplePersistenceIgnoreState", "YES",
                            "-SUEnableAutomaticChecks", "NO"] + ToolArguments.termsAccepted + extra
        config.environment = ["SHELL": "/bin/zsh", "ZDOTDIR": shellFolder.path]
        guard let app = open(project, copy: copy, config: config),
              app.bundleIdentifier == BundleRename.copyBundleID
        else {
            throw Failure(description: "the copy did not launch (or another app answered)")
        }
        return CopySession(copy: copy, app: app)
    }

    /// Opens one more project in the running copy; the answer must come from the same PID.
    func open(_ project: URL) throws(Failure) {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = false
        config.activates = true
        config.addsToRecentItems = false
        let answered = Self.open(project, copy: copy, config: config)
        guard answered?.processIdentifier == pid else {
            throw Failure(
                description: "opening \(project.lastPathComponent) went to pid \(answered?.processIdentifier ?? -1)"
            )
        }
    }

    private static func open(_ url: URL, copy: URL, config: NSWorkspace.OpenConfiguration) -> NSRunningApplication? {
        // The completion runs on a background queue: it only records the PID; the app is looked up here.
        let answer = OpenAnswer()
        NSWorkspace.shared.open([url], withApplicationAt: copy, configuration: config) { app, _ in
            answer.finish(pid: app?.processIdentifier)
        }
        let deadline = Date() + Timing.launchTimeout
        while !answer.isDone, Date() < deadline {
            RunLoop.current.run(until: Date() + Timing.shortSettle)
        }
        return answer.pid.flatMap { NSRunningApplication(processIdentifier: $0) }
    }

    /// Quit by the recorded PID (bundle id checked), force quit by PID after the timeout, then delete the copy's data.
    func quit() -> String {
        var note = "quit pid \(pid)"
        if let running = NSRunningApplication(processIdentifier: pid),
           running.bundleIdentifier == BundleRename.copyBundleID
        {
            running.terminate()
            let deadline = Date() + Timing.quitTimeout
            while !running.isTerminated, Date() < deadline {
                RunLoop.current.run(until: Date() + Timing.shortSettle)
            }
            if !running.isTerminated {
                running.forceTerminate()
                note += " (force quit by PID after \(Int(Timing.quitTimeout)) s)"
            }
        }
        Self.removeCopyData()
        return note
    }

    /// `defaults delete` and the per-app folders of the COPY only (never `com.kite.app`).
    static func removeCopyData() {
        Shell.run("/usr/bin/defaults", ["delete", BundleRename.copyBundleID]) // exit 1 when there is no domain: fine
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        for path in PathSafety.copyDataPaths(home: home, bundleID: BundleRename.copyBundleID) {
            // try? : the folder is often absent; nothing to report then.
            try? FileManager.default.removeItem(atPath: path)
        }
    }
}

/// The answer of `NSWorkspace.open`, written from its background completion.
final class OpenAnswer: @unchecked Sendable {
    // @unchecked: every access goes through `lock`.
    private let lock = NSLock()
    private var answeredPID: Int32?
    private var done = false

    func finish(pid: Int32?) {
        lock.lock()
        answeredPID = pid
        done = true
        lock.unlock()
    }

    var isDone: Bool {
        lock.lock()
        defer { lock.unlock() }
        return done
    }

    var pid: Int32? {
        lock.lock()
        defer { lock.unlock() }
        return answeredPID
    }
}
