import CoreKit
import Foundation
@testable import Kite
import Testing

/// The pure validator; `BranchNameValidatorAgreementTests` runs the same names through real git.
struct BranchNameValidatorTests {
    /// Names git accepts.
    static let valid = [
        "main", "feature/popup", "a/b/c", "tính-năng", "fix_1", "v1.2", "a.b", "a-b", "a@b", "x{y", "ü", "日本語", "a]b",
        "lock", "a.lockx", "a#b", "a'b", "a+b", "a,b", "a=b", "a%b", "a!b", "a;b", "a<b", "a>b", "a|b", "a&b", "a(b)",
    ]
    /// Names git refuses, other than for a leading or trailing "/".
    static let invalid = [
        "my branch", "a..b", "a~b", "a^b", "a:b", "a?b", "a*b", "a[b", "a\\b", "a.lock", "a.lock/b", ".a", "a/.b", "a.",
        "a//b", "@{x", "a@{b", "-a", "HEAD", "a\tb", "a\u{7F}b", "a\u{1}b",
    ]
    static let slashes = ["/a", "a/", "/"]

    @Test(arguments: valid)
    func acceptedNames(_ name: String) {
        #expect(BranchNameValidator.problem(with: name, existing: []) == nil)
    }

    @Test(arguments: invalid)
    func refusedNames(_ name: String) {
        #expect(BranchNameValidator.problem(with: name, existing: []) == .invalid)
    }

    @Test(arguments: slashes)
    func slashesHaveTheirOwnMessage(_ name: String) {
        #expect(BranchNameValidator.problem(with: name, existing: []) == .slash)
    }

    /// `git switch @` means HEAD, so the service refuses `@` although `check-ref-format` lets it pass (review 29A F5).
    @Test func theHeadShorthandIsRefused() {
        #expect(BranchNameValidator.problem(with: "@", existing: []) == .invalid)
    }

    @Test func anExistingNameIsTaken() {
        #expect(BranchNameValidator.problem(with: "main", existing: ["main"]) == .exists(name: "main"))
    }

    @Test func aDirectoryOfRefsBlocksBothWays() {
        #expect(BranchNameValidator.problem(with: "a/b", existing: ["a"]) == .refDirectory(name: "a/b", ref: "a"))
        #expect(BranchNameValidator.problem(with: "a", existing: ["a/b"]) == .refDirectory(name: "a", ref: "a/b"))
        #expect(BranchNameValidator.problem(with: "fix/di", existing: ["fix/diff-gutter"]) == nil)
    }

    @Test func theFormatProblemComesBeforeTheList() {
        #expect(BranchNameValidator.problem(with: "a b", existing: ["a b"]) == .invalid)
    }

    @Test func messagesAreTheSpecsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(BranchNameProblem.exists(name: "x").message(bundle: english) == "“x” already exists.")
        #expect(BranchNameProblem.exists(name: "x").message(bundle: vietnamese) == "“x” đã tồn tại.")
        #expect(BranchNameProblem.refDirectory(name: "x", ref: "x/y").message(bundle: english)
            == "“x” already exists as a directory of refs (x/y). Use another name.")
        #expect(BranchNameProblem.refDirectory(name: "x", ref: "x/y").message(bundle: vietnamese)
            == "“x” đã là thư mục ref (x/y). Hãy dùng tên khác.")
        #expect(BranchNameProblem.slash.message(bundle: english) == "A branch name can’t start or end with “/”.")
        #expect(BranchNameProblem.invalid.message(bundle: english).hasPrefix("Branch names can’t contain spaces"))
        #expect(BranchNameProblem.invalid.message(bundle: vietnamese).hasPrefix("Tên nhánh không được chứa"))
    }
}
