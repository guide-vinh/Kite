import Foundation
import LiveCheckCore
import Testing

/// The launch appearance written into the copy's domain as the app's `appearance.mode` (LC2 run 2, K).
struct ForcedAppearanceTests {
    @Test func keyAndValuesMatchTheAppsSetting() {
        #expect(Appearance.key == "appearance.mode")
        #expect(Appearance.light.storedJSON == "\"light\"")
        #expect(Appearance.dark.storedJSON == "\"dark\"")
    }

    @Test func appearanceIsWrittenAsJSONData() {
        #expect(Appearance.dark.defaultsEntry.writeArguments(domain: "com.kite.app.agentcheck") == [
            "write", "com.kite.app.agentcheck", "appearance.mode", "-data", "226461726b22",
        ])
        #expect(Appearance.light.defaultsEntry.value == .data(Data("\"light\"".utf8)))
    }

    @Test func readBackMatchesOnlyTheSameAppearance() throws {
        let dark = try export(["appearance.mode": Data("\"dark\"".utf8)])
        let system = try export(["appearance.mode": Data("\"system\"".utf8)])
        #expect(Appearance.dark.isStored(in: dark))
        #expect(!Appearance.light.isStored(in: dark))
        #expect(!Appearance.dark.isStored(in: system))
        #expect(!Appearance.dark.isStored(in: TerminalPrefs(exported: Data())))
    }

    @Test func darkStillPassesTheLaunchArgument() {
        #expect(Appearance.dark.launchArguments == ["-AppleInterfaceStyle", "Dark"])
        #expect(Appearance.light.launchArguments.isEmpty)
    }

    private func export(_ values: [String: Data]) throws -> TerminalPrefs {
        try TerminalPrefs(exported: PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0))
    }
}
