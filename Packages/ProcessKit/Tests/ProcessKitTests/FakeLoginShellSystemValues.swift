import Foundation
@testable import ProcessKit

/// Fixed, machine-independent values for `LoginShellSystemValues`.
enum FakeLoginShellSystemValues {
    static let home = "fake-home"
    static let userName = "fake-user"
    static let temporaryDirectory = "fake-tmp"
    static let searchPath = "fake-bin-a:fake-bin-b"
    static let localeIdentifier = "vi_VN"
    static let lang = "vi_VN.UTF-8"
    static let textEncoding = "0x1F5:0x0:0x0"

    static func make(
        home: String? = home,
        userName: String? = userName,
        temporaryDirectory: String? = temporaryDirectory,
        searchPath: String? = searchPath,
        localeIdentifier: String = localeIdentifier
    ) -> LoginShellSystemValues {
        LoginShellSystemValues(
            accountHome: { home },
            accountUserName: { userName },
            temporaryDirectory: { temporaryDirectory },
            defaultSearchPath: { searchPath },
            locale: { Locale(identifier: localeIdentifier) }
        )
    }

    /// The full clean base for `make()` with the given shell and an inherited `__CF_USER_TEXT_ENCODING`.
    static func expectedBase(shell: URL?) -> [String: String] {
        var expected = [
            "HOME": home, "USER": userName, "LOGNAME": userName, "TMPDIR": temporaryDirectory,
            "LANG": lang, "PATH": searchPath, "__CF_USER_TEXT_ENCODING": textEncoding,
        ]
        if let shell {
            expected["SHELL"] = shell.path
        }
        return expected
    }
}
