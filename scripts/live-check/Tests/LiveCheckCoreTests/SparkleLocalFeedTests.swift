import Foundation
import LiveCheckCore
import Testing

/// AR.sparkle (SPARKLEINSTALL): the local feed's places, its appcast and the hook commands of the real install.
struct SparkleLocalFeedTests {
    private let feed = SparkleLocalFeed(agentFolder: URL(filePath: "/agent", directoryHint: .isDirectory),
                                        appFolderName: "KiteAgentCheck.app")

    @Test func everythingLivesInTheFeedFolderOfTheAgentFolder() {
        #expect(feed.folder.path == "/agent/sparkle-feed")
        #expect(feed.appcast.absoluteString == "file:///agent/sparkle-feed/appcast.xml")
        #expect(feed.stagedApp.path == "/agent/sparkle-feed/staging/KiteAgentCheck.app")
        #expect(feed.archive(build: "17").path == "/agent/sparkle-feed/update-17.zip")
    }

    @Test func theAppcastOffersOneSignedItemOfTheNextBuild() throws {
        let text = SparkleLocalFeed.appcastText(
            title: "KiteAgentCheck", build: "17", shortVersion: "0.1.13",
            archive: try #require(URL(string: "http://127.0.0.1:49152/update-17.zip")),
            length: 1234, signature: "c2ln+/=", minimumSystemVersion: "14.0"
        )
        #expect(text.contains("<sparkle:version>17</sparkle:version>"))
        #expect(text.contains("<sparkle:shortVersionString>0.1.13</sparkle:shortVersionString>"))
        #expect(text.contains("url=\"http://127.0.0.1:49152/update-17.zip\" length=\"1234\""))
        #expect(text.contains("sparkle:edSignature=\"c2ln+/=\""))
        #expect(text.components(separatedBy: "<item>").count == 2, "one item")
        let document = try XMLDocument(data: Data(text.utf8))
        #expect(try document.nodes(forXPath: "//item/enclosure").count == 1, "well-formed XML")
    }

    @Test func theFixtureShellTravelsUnderTheAppsVariable() {
        #expect(SparkleLocalFeed.shellVariable == "KITE_LIVE_CHECK_SHELL", "the app's LiveCheckShellPolicy.variable")
        let shell = URL(filePath: "/agent/stubs/shell/zsh")
        let environment = SparkleLocalFeed.launchEnvironment(shell: shell, screenArguments: [])
        #expect(environment == ["KITE_LIVE_CHECK_SHELL": "/agent/stubs/shell/zsh"])
        #expect(environment["SHELL"] == nil, "Launch Services overrides SHELL")
        let placed = SparkleLocalFeed.launchEnvironment(shell: shell, screenArguments: ["-KiteLiveCheckScreen", "3"])
        #expect(placed["KITE_LIVE_CHECK_DISPLAY"] == "3", "the app's LiveCheckScreenPolicy.environmentVariable")
    }

    @Test func appcastTextIsEscaped() {
        #expect(SparkleLocalFeed.escaped("a&b<c>\"") == "a&amp;b&lt;c&gt;&quot;")
    }

    @Test func theHookCommandsNameTheirKinds() {
        let check = CopyHook.checkForUpdatesCommand(id: "u1", pid: 9)
        #expect(check[CopyHook.Field.kind] as? String == "checkForUpdates")
        #expect(check[CopyHook.Field.characters] as? String == "", "the app's command reader needs the field")
        let button = CopyHook.windowButtonCommand("Install Update", id: "u2", pid: 9)
        #expect(button[CopyHook.Field.kind] as? String == "windowButton")
        #expect(button[CopyHook.Field.characters] as? String == "Install Update")
        #expect((button[CopyHook.Field.pid] as? NSNumber)?.int32Value == 9)
    }
}
