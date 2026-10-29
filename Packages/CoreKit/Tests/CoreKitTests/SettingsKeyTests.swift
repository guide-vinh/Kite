import CoreKit
import Foundation
import Testing

struct SettingsKeyTests {
    @Test func keepsNameAndDefaultValue() {
        let key = SettingsKey(name: "editor.fontSize", defaultValue: 13.5)
        #expect(key.name == "editor.fontSize")
        #expect(key.defaultValue == 13.5)
    }

    @Test func keepsOptionalAndCollectionDefaults() {
        let optionalKey = SettingsKey<URL?>(name: "last", defaultValue: nil)
        let listKey = SettingsKey<[String]>(name: "list", defaultValue: ["a", "b"])
        #expect(optionalKey.name == "last")
        #expect(optionalKey.defaultValue == nil)
        #expect(listKey.defaultValue == ["a", "b"])
    }
}
