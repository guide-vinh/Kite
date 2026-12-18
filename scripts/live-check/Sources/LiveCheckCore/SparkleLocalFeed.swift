import Foundation

/// AR.sparkle (SPARKLEINSTALL, ADR 2026-12-05 local-feed-for-the-copy): the local update feed the copy installs a real
/// update from. Everything lives in `folder` inside the agent folder: the appcast, the update archive, and the staged
/// newer copy the archive is made of. The harness serves the folder on 127.0.0.1 only (Sparkle refuses `file` URLs);
/// the copy's Debug build takes that feed because its bundle id is the copy's. The EdDSA key is made in memory for one
/// run and never written. Pure.
public struct SparkleLocalFeed: Sendable, Equatable {
    public let folder: URL
    public let appFolderName: String

    public init(agentFolder: URL, appFolderName: String) {
        folder = agentFolder.appending(path: "sparkle-feed", directoryHint: .isDirectory)
        self.appFolderName = appFolderName
    }

    /// Info.plist keys the check writes into the copy (and so into the update made from it).
    public enum InfoKey {
        public static let feedURL = "SUFeedURL"
        public static let publicEDKey = "SUPublicEDKey"
        /// Launch Services' environment for the app: Sparkle relaunches the copy through Launch Services
        /// (`NSWorkspace openURL:`), which passes none of the harness's variables, so the fixture shell comes from
        /// here.
        public static let launchEnvironment = "LSEnvironment"
        public static let bundleVersion = "CFBundleVersion"
        public static let shortVersion = "CFBundleShortVersionString"
    }

    /// The variable the copy's Debug build takes as `SHELL` (the app's `LiveCheckShellPolicy.variable`): Launch
    /// Services always sets `SHELL` itself (measured 2026-12-05: an `LSEnvironment` `SHELL` arrives as `/bin/zsh`),
    /// while other `LSEnvironment` variables arrive as written.
    public static let shellVariable = "KITE_LIVE_CHECK_SHELL"

    /// The variable the copy's Debug build reads its screen from when launched without arguments (the app's
    /// `LiveCheckScreenPolicy.environmentVariable`): Sparkle's relaunch drops `-KiteLiveCheckScreen <id>`.
    public static let displayVariable = "KITE_LIVE_CHECK_DISPLAY"

    /// The copy's `LSEnvironment`: the fixture shell under `shellVariable`, and the screen the harness's launches pass
    /// (`screenArguments`: `CopyHook.screenArgument` and a display id, or none) under `displayVariable`.
    public static func launchEnvironment(shell: URL, screenArguments: [String]) -> [String: String] {
        var environment = [shellVariable: shell.path]
        if let index = screenArguments.firstIndex(of: CopyHook.screenArgument), index + 1 < screenArguments.count {
            environment[displayVariable] = screenArguments[index + 1]
        }
        return environment
    }

    public var appcast: URL {
        folder.appending(path: "appcast.xml")
    }

    /// The folder the newer copy is staged in before it is archived (removed right after).
    public var staging: URL {
        folder.appending(path: "staging", directoryHint: .isDirectory)
    }

    public var stagedApp: URL {
        staging.appending(path: appFolderName, directoryHint: .isDirectory)
    }

    public func archive(build: String) -> URL {
        folder.appending(path: "update-\(build).zip")
    }

    /// The appcast with one item: the update `build` (shown as `shortVersion`) at `archive` (its served URL), `length`
    /// bytes, signed with `signature` (base64 EdDSA). `minimumSystemVersion` is the copy's own
    /// (`LSMinimumSystemVersion`).
    public static func appcastText(
        title: String, build: String, shortVersion: String, archive: URL, length: Int, signature: String,
        minimumSystemVersion: String
    ) -> String {
        """
        <?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
          <channel>
            <title>\(escaped(title))</title>
            <item>
              <title>\(escaped(shortVersion)) (\(escaped(build)))</title>
              <sparkle:version>\(escaped(build))</sparkle:version>
              <sparkle:shortVersionString>\(escaped(shortVersion))</sparkle:shortVersionString>
              <sparkle:minimumSystemVersion>\(escaped(minimumSystemVersion))</sparkle:minimumSystemVersion>
              <enclosure url="\(escaped(archive.absoluteString))" length="\(length)" type="application/octet-stream" \
        sparkle:edSignature="\(escaped(signature))"/>
            </item>
          </channel>
        </rss>

        """
    }

    /// XML text and attribute escaping.
    public static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
