import CoreKit
import Foundation
@testable import Kite
import Testing

/// The rail's pure models: initials, avatar colours, terminal status, git snapshot and the ⌥⌘ slots.
struct ProjectRailModelTests {
    @Test(arguments: [
        ("maple-web", "GW"), ("SwiftTerm", "ST"), ("api-gateway", "AG"), ("Kite", "Ki"), ("dotfiles", "Do"),
        ("snake_case_name", "SC"), ("my project", "MP"), ("  spaced  out  ", "SO"), ("_private", "Pr"),
        ("", ""), ("a", "A"), ("x-", "X"), ("2048", "20"), ("web3-app", "WA"), ("3d-viewer", "3V"),
        ("🚀rocket", "🚀r"), ("🚀-🛸", "🚀🛸"), ("đồ-án", "ĐÁ"), ("élan", "Él"), ("e\u{301}cole", "E\u{301}c"),
        ("APIGateway", "AP"), ("mapleWeb", "GW"),
    ])
    func initials(name: String, expected: String) {
        #expect(ProjectInitials.make(from: name) == expected)
    }

    @Test func initialsNeverExceedTwoCharacters() {
        for name in ["a-b-c-d", "OneTwoThree", "x y z", "👨‍👩‍👧‍👦family", "ab"] {
            #expect(ProjectInitials.make(from: name).count <= 2, "\(name)")
        }
        #expect(ProjectInitials.make(from: "👨‍👩‍👧‍👦family") == "👨‍👩‍👧‍👦f") // One grapheme, not its scalars.
    }

    /// Fixed expectations (FNV-1a 64 of the path, mod 7): the same on every launch and machine.
    @Test(arguments: [
        ("/projects/kite", ProjectAvatarColor.violet),
        ("/projects/maple-web", .graphite),
        ("/projects/SwiftTerm", .teal),
        ("/projects/api-gateway", .sky),
        ("/projects/e", .dusk),
    ])
    func avatarColorIsFixedPerPath(path: String, expected: ProjectAvatarColor) {
        #expect(ProjectAvatarColor(path: URL(filePath: path, directoryHint: .isDirectory)) == expected)
        #expect(ProjectAvatarColor(path: URL(filePath: path, directoryHint: .notDirectory)) == expected)
    }

    @Test func avatarHashIsFNV1a64() {
        #expect(ProjectAvatarColor.fnv1a("") == 0xCBF2_9CE4_8422_2325)
        #expect(ProjectAvatarColor.fnv1a("/projects/kite") == 0x5EB7_49EE_5B52_30D2)
    }

    @Test func avatarColorsSpreadOverSeveralPaths() {
        let colors = Set(["a", "b", "c", "d", "e", "f"].map {
            ProjectAvatarColor(path: URL(filePath: "/projects/\($0)", directoryHint: .isDirectory))
        })
        #expect(colors.count >= 4)
    }

    @Test(arguments: [
        ([TerminalForegroundActivity](), false, ProjectClaudeActivity.none),
        ([.idle], false, .none),
        ([.running(processNames: ["claude"])], true, .running),
        ([.running(processNames: ["Claude"])], true, .running),
        ([.running(processNames: ["node"])], true, .none),
        ([.running(processNames: [])], true, .none),
        ([.idle, .running(processNames: ["git", "less"]), .running(processNames: ["CLAUDE"])], true, .running),
        ([.running(processNames: ["claude-code"])], true, .none),
        // Native installer: named by its version, flagged by TerminalKit from the executable path.
        ([.running(processNames: ["2.1.3"], includesClaude: true)], true, .running),
        ([.idle, .running(processNames: ["git"]), .running(processNames: ["2"], includesClaude: true)], true, .running),
        ([.running(processNames: ["2.1.3"], includesClaude: false)], true, .none),
    ])
    func terminalStatus(activities: [TerminalForegroundActivity], running: Bool, claude: ProjectClaudeActivity) {
        let status = ProjectTerminalStatus(activities: activities)
        #expect(status.isTerminalRunning == running)
        #expect(status.claude == claude)
    }

    @Test func snapshotFromGitState() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let locale = Locale(identifier: "en")
        for state in [GitPanelState.waitingForEnvironment, .loading, .notARepository, .unavailable] {
            #expect(ProjectRailSnapshot(gitState: state) == ProjectRailSnapshot(branch: nil, changedFileCount: 0))
        }
        let changes = [
            GitStatusFactory.change("a.swift", worktree: .modified),
            GitStatusFactory.change("b.swift", index: .added),
            GitStatusFactory.change("c.txt", kind: .untracked),
        ]
        let ready = GitPanelState.ready(GitStatusPresentation(status: GitStatusFactory.status(changes: changes)))
        let snapshot = ProjectRailSnapshot(gitState: ready, bundle: english, locale: locale)
        #expect(snapshot.branch == "main")
        #expect(snapshot.changedFileCount == 3)
        let detached = GitPanelState.ready(GitStatusPresentation(status: GitStatusFactory.status(
            head: .detached(oid: "1a2b3c4d5e6f7a8b9c0d1a2b3c4d5e6f7a8b9c0d")
        )))
        let detachedSnapshot = ProjectRailSnapshot(gitState: detached, bundle: english, locale: locale)
        #expect(detachedSnapshot.branch == "Detached at 1a2b3c4")
        #expect(detachedSnapshot.changedFileCount == 0)
    }

    @Test func shortcutSlots() {
        #expect(ProjectShortcutSlot.index(forSlot: 1, count: 3) == 0)
        #expect(ProjectShortcutSlot.index(forSlot: 3, count: 3) == 2)
        #expect(ProjectShortcutSlot.index(forSlot: 4, count: 3) == nil)
        #expect(ProjectShortcutSlot.index(forSlot: 9, count: 3) == 2)
        #expect(ProjectShortcutSlot.index(forSlot: 9, count: 12) == 11)
        #expect(ProjectShortcutSlot.index(forSlot: 8, count: 12) == 7)
        #expect(ProjectShortcutSlot.index(forSlot: 0, count: 3) == nil)
        #expect(ProjectShortcutSlot.index(forSlot: 10, count: 12) == nil)
        #expect(ProjectShortcutSlot.index(forSlot: 9, count: 0) == nil)
        #expect(ProjectShortcutSlot.slot(forIndex: 0, count: 3) == 1)
        #expect(ProjectShortcutSlot.slot(forIndex: 2, count: 3) == 3)
        #expect(ProjectShortcutSlot.slot(forIndex: 8, count: 12) == nil)
        #expect(ProjectShortcutSlot.slot(forIndex: 11, count: 12) == 9)
        #expect(ProjectShortcutSlot.slot(forIndex: 3, count: 3) == nil)
    }
}
