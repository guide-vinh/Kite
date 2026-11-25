import CoreKit
import Foundation
import GitKit
import Testing

/// `GitBranchNameRules`: one test per rule, the collisions, the slug and the suggestion.
struct GitBranchNameRulesTests {
    private func issues(
        _ name: String,
        branches: [String] = [],
        folders: [String] = []
    ) -> [GitBranchNameIssue] {
        GitBranchNameRules.issues(for: name, existingBranches: branches, existingFolderNames: folders)
    }

    @Test(arguments: ["feature/new-ui", "ü", "日本/ブランチ", "a.b", "a./b", "x/HEAD", "@/x", "a@b", "x.lockx", "a-"])
    func validNamesHaveNoIssue(_ name: String) {
        #expect(issues(name).isEmpty)
    }

    @Test func empty() {
        #expect(issues("") == [.empty])
    }

    @Test func leadingDash() {
        #expect(issues("-x") == [.startsWithDash])
    }

    @Test func reservedNames() {
        #expect(issues("HEAD") == [.reservedName])
        #expect(issues("@") == [.reservedName])
        #expect(GitBranchNameRules.formatIssues(for: "@").isEmpty)
        #expect(issues("head").isEmpty)
    }

    @Test(arguments: ["a b", "a~b", "a^b", "a:b", "a?b", "a*b", "a[b", "a\\b", "a\tb", "a\nb", "a\u{7F}b", "a\u{01}"])
    func forbiddenCharacters(_ name: String) {
        #expect(issues(name) == [.forbiddenCharacter])
    }

    @Test func doubleDot() {
        #expect(issues("a..b") == [.doubleDot])
    }

    @Test func atBrace() {
        #expect(issues("a@{b") == [.atBrace])
        #expect(issues("@{-1}") == [.atBrace])
    }

    @Test(arguments: ["/a", "a/", "a//b"])
    func emptyComponents(_ name: String) {
        #expect(issues(name) == [.emptyComponent])
    }

    @Test func componentStartingWithDot() {
        #expect(issues(".a") == [.componentStartsWithDot])
        #expect(issues("a/.b") == [.componentStartsWithDot])
    }

    @Test func componentEndingInLock() {
        #expect(issues("a.lock") == [.componentEndsWithLock])
        #expect(issues("a.lock/b") == [.componentEndsWithLock])
    }

    @Test func endingWithDot() {
        #expect(issues("a.") == [.endsWithDot])
    }

    @Test func severalRulesAtOnce() {
        #expect(issues("-a b..") == [.startsWithDash, .forbiddenCharacter, .doubleDot, .endsWithDot])
    }

    @Test func existingBranchIgnoringCase() {
        #expect(issues("Feature", branches: ["feature"]) == [.branchExists(existing: "feature")])
        #expect(issues("feature", branches: ["main", "feature"]) == [.branchExists(existing: "feature")])
        #expect(issues("ü", branches: ["Ü"]) == [.branchExists(existing: "Ü")])
        #expect(issues("u\u{0308}", branches: ["\u{00FC}"]) == [.branchExists(existing: "\u{00FC}")])
    }

    @Test func fileFolderCollisionsBothWays() {
        #expect(issues("a/b", branches: ["a"]) == [.branchPathConflict(existing: "a")])
        #expect(issues("a", branches: ["a/b"]) == [.branchPathConflict(existing: "a/b")])
        #expect(issues("A/c", branches: ["a/b"]).isEmpty)
        #expect(issues("A/b/c", branches: ["a/B"]) == [.branchPathConflict(existing: "a/B")])
        #expect(issues("ab", branches: ["a"]).isEmpty)
    }

    @Test func existingFolderIgnoringCase() {
        #expect(issues("feature/x", folders: ["Feature-X"]) == [.folderExists(name: "Feature-X")])
        #expect(issues("feature/y", folders: ["Feature-X"]).isEmpty)
    }

    @Test func collisionsAreNotCheckedForMalformedNames() {
        #expect(issues("a..b", branches: ["a..b"]) == [.doubleDot])
    }

    @Test func slugReplacesSlashes() {
        #expect(GitBranchNameRules.slug(for: "feature/ui/new") == "feature-ui-new")
        #expect(GitBranchNameRules.slug(for: "plain") == "plain")
    }

    @Test func suggestionTakesTheSmallestFreeNumber() {
        #expect(GitBranchNameRules.suggestion(existingBranches: [], existingFolderNames: []) == "ai-session-1")
        #expect(GitBranchNameRules.suggestion(
            existingBranches: ["ai-session-1", "AI-Session-3"], existingFolderNames: ["ai-session-2"]
        ) == "ai-session-4")
        #expect(GitBranchNameRules.suggestion(
            existingBranches: ["ai-session-2"], existingFolderNames: []
        ) == "ai-session-1")
    }

    @Test func suggestionAvoidsAPathConflict() {
        #expect(GitBranchNameRules.suggestion(
            existingBranches: ["ai-session-1/x"], existingFolderNames: []
        ) == "ai-session-2")
    }
}
