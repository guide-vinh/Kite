import Foundation
@testable import ProcessKit
import Testing

struct LoginShellBaseEnvironmentTests {
    private typealias Fake = FakeLoginShellSystemValues
    private static let shell = URL(fileURLWithPath: "fake-shell", relativeTo: FileManager.default.temporaryDirectory)
    private static let inherited = [
        "__CF_USER_TEXT_ENCODING": Fake.textEncoding, "CLAUDE_CODE_CHILD_SESSION": "1", "FOO": "bar",
    ]

    @Test func allValuesPresentGivesExactlyTheAllowlist() {
        let base = LoginShellBaseEnvironment.make(inherited: Self.inherited, shell: Self.shell, values: Fake.make())
        #expect(base == Fake.expectedBase(shell: Self.shell))
        #expect(Set(base.keys) == LoginShellBaseEnvironmentKey.all)
    }

    @Test func logNameEqualsUser() {
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: Fake.make(userName: "someone"))
        #expect(base["USER"] == "someone")
        #expect(base["LOGNAME"] == "someone")
    }

    @Test func missingValuesAreOmitted() {
        let values = Fake.make(home: nil, userName: nil, temporaryDirectory: nil, searchPath: nil)
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: values)
        #expect(base == ["LANG": Fake.lang])
    }

    @Test func emptyValuesAreOmitted() {
        let values = Fake.make(home: "", userName: "", temporaryDirectory: "", searchPath: "")
        let base = LoginShellBaseEnvironment.make(
            inherited: ["__CF_USER_TEXT_ENCODING": ""], shell: nil, values: values
        )
        #expect(base == ["LANG": Fake.lang])
    }

    @Test func textEncodingAbsentFromInheritedIsAbsent() {
        let base = LoginShellBaseEnvironment.make(inherited: ["FOO": "bar"], shell: Self.shell, values: Fake.make())
        #expect(base["__CF_USER_TEXT_ENCODING"] == nil)
        #expect(base["FOO"] == nil)
        #expect(base.count == LoginShellBaseEnvironmentKey.all.count - 1)
    }

    @Test(arguments: ["en", "en_001", "es_419"])
    func localeWithoutCountryRegionHasNoLang(identifier: String) {
        let values = Fake.make(localeIdentifier: identifier)
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: values)
        #expect(base["LANG"] == nil)
        #expect(base["HOME"] == Fake.home)
    }

    @Test func posixLocaleNameUsesLanguageAndCountry() {
        #expect(POSIXLocaleName.make(for: Locale(identifier: "en_US")) == "en_US.UTF-8")
        #expect(POSIXLocaleName.make(for: Locale(identifier: "vi_VN")) == "vi_VN.UTF-8")
        #expect(POSIXLocaleName.make(for: Locale(identifier: "en_001")) == nil)
    }
}
