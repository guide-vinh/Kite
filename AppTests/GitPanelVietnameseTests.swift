import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The git panel's labels follow the view's `\.locale`, not the process's language (VIGIT): each view is hosted with a
/// Vietnamese locale while the test process runs in English, and an assistive app must find the Vietnamese text in its
/// accessibility tree. Each expected value also differs from its English one, so a label left in the process's
/// language fails.
@MainActor
@Suite(.serialized)
struct GitPanelVietnameseTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let english = Locale(identifier: "en")
    private static let windowSize = NSSize(width: 480, height: 320)
    private static let shortOID = "a1b2c3d"

    private func vietnamese(_ key: String, table: String) throws -> String {
        let value = try LocalizationBundle.bundle(for: "vi").localizedString(forKey: key, value: nil, table: table)
        let english = try LocalizationBundle.bundle(for: "en").localizedString(forKey: key, value: nil, table: table)
        #expect(value != key && value != english, "\(key) has its own Vietnamese text")
        return value
    }

    /// Hosts `view` in Vietnamese and finds the element an assistive app reads as `label` (its label, or a static
    /// text's value).
    private func element(labelled label: String, in view: some View) async -> (NSWindow, NSObject?) {
        let content = view
            .environment(\.locale, Self.vietnamese)
            .environment(\.palette, Palette(theme: .kiteSky))
            .frame(width: Self.windowSize.width)
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize)
        window.orderFront(nil)
        return await (window, AccessibilityElementFinder.element(showing: label, in: window))
    }

    private func expectShown(
        _ label: String, in view: some View, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        let (window, found) = await element(labelled: label, in: view)
        defer { window.close() }
        #expect(found != nil, "“\(label)” is on screen", sourceLocation: sourceLocation)
    }

    private func row(_ path: String, in section: GitSectionKind) -> GitChangeRow {
        let change = switch section {
        case .staged: GitStatusFactory.change(path, index: .modified)
        case .untracked: GitStatusFactory.change(path, worktree: .untracked, kind: .untracked)
        case .unstaged, .conflicted: GitStatusFactory.change(path, worktree: .modified)
        }
        return GitChangeRow(change: change, section: section)
    }

    @Test(arguments: [
        (GitSectionKind.staged, "git.section.staged"), (.unstaged, "git.section.unstaged"),
        (.untracked, "git.section.untracked"), (.conflicted, "git.section.conflicted"),
    ])
    func theSectionHeaderIsInVietnamese(kind: GitSectionKind, key: String) async throws {
        let title = try vietnamese(key, table: "Workspace")
        #expect(kind.title(locale: Self.vietnamese) == title)
        let section = GitChangeSection(kind: kind, rows: [row("a.txt", in: kind)])
        await expectShown(title, in: GitSectionHeaderView(section: section, performLink: {}))
    }

    @Test func theAmendingLabelIsInVietnamese() async throws {
        let sentence = try vietnamese("git.commit.amending", table: "Git")
            .replacingOccurrences(of: "%@", with: Self.shortOID)
        #expect(sentence == "Đang sửa \(Self.shortOID)")
        await expectShown(sentence, in: CommitAmendingLabel(shortOID: Self.shortOID))
    }

    @Test func theRowButtonsAreInVietnamese() async throws {
        let discard = try vietnamese("git.changes.discard", table: "Git")
        let unstage = try vietnamese("git.changes.unstage", table: "Git")
        await expectShown(discard, in: GitRowActionsView(row: row("a.txt", in: .unstaged), perform: { _ in }))
        await expectShown(unstage, in: GitRowActionsView(row: row("a.txt", in: .staged), perform: { _ in }))
    }

    @Test func theRowIsSpokenInVietnamese() async throws {
        let modified = try vietnamese("git.status.modified", table: "Workspace")
        let discard = try vietnamese("git.changes.discard", table: "Git")
        let row = row("src/a.txt", in: .unstaged)
        let label = row.accessibilityLabel(locale: Self.vietnamese)
        #expect(label == "a.txt, src, \(modified)")
        let (window, found) = await element(labelled: label, in: GitChangeRowView(row: row, perform: { _ in }))
        defer { window.close() }
        let element = try #require(found)
        #expect(AccessibilityElementFinder.customActionNames(of: element).contains(discard))
    }

    @Test func theCommitToastIsInVietnamese() async {
        let success = CommitSuccess(shortOID: Self.shortOID, subject: "Add b")
        let text = success.text(locale: Self.vietnamese)
        #expect(text == "Đã commit \(Self.shortOID) · Add b")
        #expect(text != success.text(locale: Self.english))
        await expectShown(text, in: CommitSuccessTextView(success: success))
    }

    @Test func theAmendCardIsInVietnamese() async throws {
        let title = try vietnamese("git.commit.amend.confirm.title", table: "Git")
        let card = GitAmendCard(shortOID: Self.shortOID, subject: "Add b", ahead: 2)
        #expect(card.title(locale: Self.vietnamese) == title)
        #expect(card.message(locale: Self.vietnamese) != card.message(locale: Self.english))
        await expectShown(title, in: GitAmendCardContent(card: card, room: 300, cancel: {}, confirm: {}))
    }

    @Test func theBranchPopupEmptyAndCreateRowsAreInVietnamese() async throws {
        let vi = try LocalizationBundle.bundle(for: "vi")
        let empty = BranchPopupText.emptyTitle("zz", bundle: vi, locale: Self.vietnamese)
        #expect(empty == "Không có nhánh khớp “zz”")
        await expectShown(empty, in: BranchPopupEmptyView(query: "zz", source: "main"))
        let create = BranchPopupText.createTitle("zz", bundle: vi, locale: Self.vietnamese)
        #expect(create != BranchPopupText.createTitle("zz", bundle: .main, locale: Self.english))
        let row = BranchCreateRow(name: "zz", source: "main", problem: nil, isBlocked: false)
        await expectShown(create, in: BranchCreateRowView(row: row, isSelected: false))
    }

    @Test func theBranchRowsFollowThePopupsLocale() async throws {
        let branch = GitBranch(
            name: "feature", isCurrent: false, upstream: nil, lastCommitDate: Date().addingTimeInterval(-185),
            subject: "s", shortOID: "abc1234"
        )
        let fixture = await BranchPopupFixture(branches: [branch], status: GitStatusFactory.status())
        fixture.popup.use(locale: Self.vietnamese)
        await fixture.open()
        let row = try #require(fixture.popup.content.rows.first { $0.title == "feature" })
        #expect(row.date == "3 phút trước")
        fixture.popup.use(locale: Self.english)
        #expect(fixture.popup.content.rows.first { $0.title == "feature" }?.date == "3 min ago")
    }
}
