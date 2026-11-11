import AppKit
import Foundation
@testable import Kite
import Testing

/// Brief 43 Peer 5 item 3: the popups' strings built in code (`String(localized:)` and the `SearchText` /
/// `EditorText` helpers) read only `Bundle.main`'s tables, so a Vietnamese render (`\.locale` = vi) showed them in
/// the test host's language: Find in Files (`FindQueryBar`, `FindFiltersView`, `FindPopupHeader`, `FindInFilesPopup`,
/// `FindResultsList`, `FindPreviewPane`), Quick Open / Recent Files, Go to Line, Search Everywhere, the branch popup,
/// the project switcher and the diff state. Each view now reads the `.lproj` of its locale (`LocalizedBundle`), as
/// `VietnameseWorkspaceStringsTests` checks for the workspace. The Find in Files fields are checked in the hosted
/// popup; the other strings by the calls the views make.
@MainActor
struct VietnameseOverlayStringsTests {
    private static let vietnamese = Locale(identifier: "vi")

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: Self.vietnamese)
    }

    private func string(_ key: String.LocalizationValue, table: String) -> String {
        String(localized: key, table: table, bundle: bundle, locale: Self.vietnamese)
    }

    /// The real popup with `\.locale` = vi: the three fields' placeholders and VoiceOver labels are Vietnamese.
    @Test func findInFilesFieldsAreVietnameseInThePopup() async throws {
        let hosted = try await FindPopupFieldWindow.make(locale: Self.vietnamese)
        defer { hosted.window.close() }
        let fields = hosted.fields
        #expect(fields.map { $0.placeholderString ?? "" }
            == ["Tìm kiếm", "Bao gồm, vd. *.swift, docs/*", "Loại trừ, vd. *.min.js"])
        #expect(fields.map { $0.accessibilityLabel() ?? "" }
            == ["Tìm trong các tệp", "Tệp cần bao gồm", "Tệp cần loại trừ"])
    }

    @Test func findInFilesStringsAreVietnamese() {
        #expect(string("find.option.matchCase", table: "Search") == "Phân biệt chữ hoa/thường")
        #expect(string("find.option.wholeWord", table: "Search") == "Khớp nguyên từ")
        #expect(string("find.option.regex", table: "Search") == "Dùng biểu thức chính quy")
        #expect(string("findPopup.title", table: "Search") == "Tìm trong các tệp")
        #expect(string("find.searching", table: "Search") == "Đang tìm…")
        #expect(SearchText.popupSummary(matches: 12, files: 3, bundle: bundle, locale: Self.vietnamese)
            == "Kết quả: 12 · Tệp: 3")
        #expect(SearchText.truncatedNotice(limit: 2000, bundle: bundle, locale: Self.vietnamese)
            .hasPrefix("Đang hiển thị"))
    }

    @Test func quickOpenAndRecentFilesAreVietnamese() {
        #expect(string("quickOpen.placeholder", table: "Search") == "Mở nhanh — tên tệp hoặc thư mục")
        #expect(string("quickOpen.accessibility.field", table: "Search") == "Mở nhanh")
        #expect(string("recentFiles.placeholder", table: "Search") == "Tệp gần đây")
        #expect(string("quickOpen.indexing", table: "Search") == "Đang lập chỉ mục…")
        #expect(string("quickOpen.noMatches", table: "Search") == "Không có kết quả phù hợp")
        #expect(string("recentFiles.empty", table: "Search") == "Không có tệp nào đang mở")
    }

    @Test func goToLineSearchEverywhereBranchSwitcherAndDiffAreVietnamese() {
        #expect(string("editor.goToLine.placeholder", table: "Editor") == "Số dòng, hoặc dòng:cột")
        #expect(string("editor.goToLine.accessibility", table: "Editor") == "Đi tới dòng")
        #expect(string("editor.goToLine.invalid", table: "Editor") == "Hãy nhập số dòng, hoặc dòng:cột.")
        #expect(EditorText.goToLineRange(lineCount: 120, bundle: bundle, locale: Self.vietnamese) == "Dòng 1 đến 120")
        #expect(string("searchEverywhere.placeholder", table: "Search") == "Tìm tệp, hành động và cài đặt")
        #expect(string("git.branch.placeholder", table: "Git") == "Chuyển hoặc tạo nhánh…")
        #expect(string("git.diff.size.none", table: "Git") == "không có")
        #expect(String(localized: "projectSwitcher.placeholder", bundle: bundle, locale: Self.vietnamese)
            == "Chuyển sang dự án…")
    }

    /// The read-only and deleted notices of the editor pane (`EditorPaneView`, item 8) follow the view's language too.
    @Test func editorPaneNoticesAreVietnamese() {
        #expect(EditorNotice.readOnlyNotWritable.message(bundle: bundle, locale: Self.vietnamese)
            == "Chỉ đọc — bạn không có quyền thay đổi tệp này")
        #expect(EditorNotice.deletedOnDisk.message(bundle: bundle, locale: Self.vietnamese)
            == "Đã bị xóa trên ổ đĩa — không thể lưu")
    }
}
