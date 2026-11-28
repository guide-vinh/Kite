import Foundation
@testable import ProcessKit
import Testing

struct LoginShellBaseEnvironmentTests {
    private typealias Fake = FakeLoginShellSystemValues
    private static let shell = URL(fileURLWithPath: "fake-shell", relativeTo: FileManager.default.temporaryDirectory)
    private static let agentSocket = FileManager.default.temporaryDirectory.appendingPathComponent("agent.sock").path
    private static let inherited = [
        "__CF_USER_TEXT_ENCODING": Fake.textEncoding, "SSH_AUTH_SOCK": agentSocket,
        "CLAUDE_CODE_CHILD_SESSION": "1", "FOO": "bar",
    ]

    @Test func allValuesPresentGivesExactlyTheAllowlist() {
        let base = LoginShellBaseEnvironment.make(inherited: Self.inherited, shell: Self.shell, values: Fake.make())
        #expect(base == Fake.expectedBase(shell: Self.shell).merging(["SSH_AUTH_SOCK": Self.agentSocket]) { $1 })
        #expect(Set(base.keys) == LoginShellBaseEnvironmentKey.all.subtracting(["LC_CTYPE"]))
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
        let notInherited: Set = ["LC_CTYPE", "__CF_USER_TEXT_ENCODING", "SSH_AUTH_SOCK"]
        #expect(Set(base.keys) == LoginShellBaseEnvironmentKey.all.subtracting(notInherited))
    }

    @Test(arguments: ["en", "en_001", "es_419"])
    func localeWithoutCountryRegionHasNoLang(identifier: String) {
        let values = Fake.make(localeIdentifier: identifier)
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: values)
        #expect(base["LANG"] == nil)
        #expect(base["LC_CTYPE"] == "UTF-8")
        #expect(base["HOME"] == Fake.home)
    }

    @Test func installedLocaleSendsLangAndNoCharacterType() {
        let values = Fake.make(localeIdentifier: "vi_VN", installedLocales: ["vi_VN.UTF-8"])
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: values)
        #expect(base["LANG"] == "vi_VN.UTF-8")
        #expect(base["LC_CTYPE"] == nil)
    }

    @Test(arguments: ["vi_VN", "en_VN"])
    func localeMacOSLacksSendsCharacterTypeAndNoLang(identifier: String) {
        let values = Fake.make(localeIdentifier: identifier, installedLocales: [])
        let base = LoginShellBaseEnvironment.make(inherited: [:], shell: nil, values: values)
        #expect(base["LANG"] == nil)
        #expect(base["LC_CTYPE"] == "UTF-8")
    }

    private static let seededBase = ["LC_CTYPE": "UTF-8"]

    @Test(arguments: [
        ["LC_CTYPE": "UTF-8", "LANG": "de_DE.ISO8859-1"],
        ["LC_CTYPE": "UTF-8", "LC_ALL": "de_DE.ISO8859-1"],
    ])
    func seedIsDroppedWhenTheUserChoseALocale(captured: [String: String]) {
        let result = LoginShellBaseEnvironment.removingUnusedLocaleSeed(from: captured, base: Self.seededBase)
        #expect(result["LC_CTYPE"] == nil)
        #expect(result.count == captured.count - 1)
    }

    @Test func seedStaysWhenTheUserChoseNothing() {
        let captured = ["LC_CTYPE": "UTF-8", "HOME": "x"]
        #expect(LoginShellBaseEnvironment.removingUnusedLocaleSeed(from: captured, base: Self.seededBase) == captured)
    }

    @Test func userCharacterTypeIsNeverRemoved() {
        let captured = ["LC_CTYPE": "en_GB.UTF-8", "LANG": "de_DE.UTF-8"]
        #expect(LoginShellBaseEnvironment.removingUnusedLocaleSeed(from: captured, base: Self.seededBase) == captured)
    }

    @Test func withoutASeedTheCaptureIsUnchanged() {
        let captured = ["LC_CTYPE": "UTF-8", "LANG": "de_DE.UTF-8"]
        let base = ["LANG": "en_US.UTF-8"]
        #expect(LoginShellBaseEnvironment.removingUnusedLocaleSeed(from: captured, base: base) == captured)
    }
}
