import Foundation
import LiveCheckCore
import Testing

struct InfoPlistRenameTests {
    let identity = CopyIdentity()

    func plist(
        _ dictionary: [String: Any],
        format: PropertyListSerialization.PropertyListFormat = .xml
    ) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: dictionary, format: format, options: 0)
    }

    func decode(_ data: Data) throws -> ([String: Any], PropertyListSerialization.PropertyListFormat) {
        var format = PropertyListSerialization.PropertyListFormat.xml
        let object = try PropertyListSerialization.propertyList(from: data, options: [], format: &format)
        return try (#require(object as? [String: Any]), format)
    }

    var source: [String: Any] {
        [
            "CFBundleIdentifier": "com.kite.app", "CFBundleExecutable": "Kite", "CFBundleName": "Kite",
            "CFBundleDisplayName": "Kite", "CFBundleVersion": "2", "CFBundleLocalizations": ["en", "vi"],
        ]
    }

    @Test(arguments: [PropertyListSerialization.PropertyListFormat.xml, .binary])
    func renamesTheFourKeysAndKeepsTheRestAndTheFormat(format: PropertyListSerialization.PropertyListFormat) throws {
        let result = try InfoPlistRename(identity: identity).rename(plist(source, format: format))
        let (renamed, resultFormat) = try decode(result.data)
        #expect(resultFormat == format)
        #expect(renamed["CFBundleIdentifier"] as? String == "com.kite.app.agentcheck")
        #expect(renamed["CFBundleExecutable"] as? String == "KiteAgentCheck")
        #expect(renamed["CFBundleName"] as? String == "KiteAgentCheck")
        #expect(renamed["CFBundleDisplayName"] as? String == "KiteAgentCheck")
        #expect(renamed["CFBundleVersion"] as? String == "2")
        #expect(renamed["CFBundleLocalizations"] as? [String] == ["en", "vi"])
        #expect(renamed["SUEnableAutomaticChecks"] as? Bool == false)
        #expect(renamed["SUAutomaticallyUpdate"] as? Bool == false)
        #expect(renamed.count == source.count + CopyUpdaterSettings.infoPlistValues.count)
        #expect(result.sourceExecutable == "Kite")
        #expect(result.sourceBundleID == "com.kite.app")
    }

    @Test func resultIsNeverTheUsersIdNorTheSourceId() throws {
        let result = try InfoPlistRename(identity: identity).rename(plist(source))
        let (renamed, _) = try decode(result.data)
        let id = try #require(renamed["CFBundleIdentifier"] as? String)
        #expect(id != identity.protectedBundleID)
        #expect(id != result.sourceBundleID)
    }

    @Test func addsDisplayNameWhenTheSourceHasNone() throws {
        var withoutDisplayName = source
        withoutDisplayName["CFBundleDisplayName"] = nil
        let (renamed, _) = try decode(InfoPlistRename(identity: identity).rename(plist(withoutDisplayName)).data)
        #expect(renamed["CFBundleDisplayName"] as? String == "KiteAgentCheck")
    }

    @Test func sourceThatAlreadyIsTheCopyIsFine() throws {
        var copy = source
        copy["CFBundleIdentifier"] = identity.bundleID
        copy["CFBundleExecutable"] = identity.executableName
        let result = try InfoPlistRename(identity: identity).rename(plist(copy))
        #expect(result.sourceBundleID == identity.bundleID)
    }

    @Test func unreadablePlistThrows() {
        #expect(throws: InfoPlistRenameError.self) {
            try InfoPlistRename(identity: identity).rename(Data("not a plist".utf8))
        }
    }

    @Test func arrayPlistIsNotADictionary() throws {
        let data = try PropertyListSerialization.data(fromPropertyList: ["a"], format: .xml, options: 0)
        #expect(throws: InfoPlistRenameError.notADictionary) {
            try InfoPlistRename(identity: identity).rename(data)
        }
    }

    @Test func missingExecutableThrows() throws {
        var broken = source
        broken["CFBundleExecutable"] = nil
        #expect(throws: InfoPlistRenameError.missingExecutable) {
            try InfoPlistRename(identity: identity).rename(plist(broken))
        }
    }

    @Test func missingIdentifierThrows() throws {
        var broken = source
        broken["CFBundleIdentifier"] = nil
        #expect(throws: InfoPlistRenameError.missingIdentifier) {
            try InfoPlistRename(identity: identity).rename(plist(broken))
        }
    }

    @Test func validateRefusesTheUsersIdAndAnUnchangedId() {
        let rename = InfoPlistRename(identity: identity)
        #expect(throws: InfoPlistRenameError.resultIsProtected("com.kite.app")) {
            try rename.validate(resultID: "com.kite.app", sourceID: "com.other.app")
        }
        #expect(throws: InfoPlistRenameError.resultEqualsSource("com.other.app")) {
            try rename.validate(resultID: "com.other.app", sourceID: "com.other.app")
        }
        #expect(throws: Never.self) {
            try rename.validate(resultID: identity.bundleID, sourceID: identity.bundleID)
        }
    }
}
