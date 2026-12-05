@testable import CoreKit
import Foundation
import Testing

/// The `GitError` cases of the hunk service (HUNKS), in English and Vietnamese.
struct GitErrorHunkCaseTests {
    struct Expectation: Sendable, CustomTestStringConvertible {
        let error: GitError
        let english: String
        let vietnamese: String

        var testDescription: String {
            english
        }
    }

    static let expectations: [Expectation] = [
        Expectation(
            error: .hunkStale,
            english: "This part of the file changed after the diff was shown. Nothing was changed; check the updated "
                + "diff and try again.",
            vietnamese: "Phần này của tệp đã thay đổi sau khi diff được hiển thị. Chưa có gì bị thay đổi; hãy xem diff "
                + "mới rồi thử lại."
        ),
        Expectation(
            error: .hunkConflicted,
            english: "This file has a merge conflict. Resolve it before staging or discarding parts of it.",
            vietnamese: "Tệp này đang có xung đột merge. Hãy giải quyết xung đột trước khi stage hoặc hủy từng phần."
        ),
        Expectation(
            error: .hunkUnsupported(.binary),
            english: "Binary files cannot be staged or discarded in parts. Use the whole-file actions instead.",
            vietnamese: "Không thể stage hoặc hủy từng phần của tệp nhị phân. Hãy dùng thao tác cho cả tệp."
        ),
        Expectation(
            error: .hunkUnsupported(.typeChange),
            english: "This change replaces the whole file entry, so it cannot be split into parts. Use the whole-file "
                + "actions instead.",
            vietnamese: "Thay đổi này thay cả mục tệp nên không thể tách thành từng phần. Hãy dùng thao tác cho cả tệp."
        ),
        Expectation(
            error: .hunkUnsupported(.submodule),
            english: "This change replaces the whole file entry, so it cannot be split into parts. Use the whole-file "
                + "actions instead.",
            vietnamese: "Thay đổi này thay cả mục tệp nên không thể tách thành từng phần. Hãy dùng thao tác cho cả tệp."
        ),
        Expectation(
            error: .hunkUnsupported(.undecodableText),
            english: "This part holds text Kite cannot read exactly, so it cannot be applied on its own. Use the "
                + "whole-file actions instead.",
            vietnamese: "Phần này có văn bản Kite không đọc chính xác được nên không thể áp dụng riêng. Hãy dùng thao "
                + "tác cho cả tệp."
        ),
        Expectation(
            error: .hunkUnsupported(.newFile),
            english: "This file is new, so discarding this part would delete it. Use the file’s Discard, which moves "
                + "it to the Trash.",
            vietnamese: "Tệp này là tệp mới nên bỏ phần này sẽ xóa tệp. Hãy dùng Bỏ thay đổi của tệp, thao tác này "
                + "chuyển tệp vào Thùng rác."
        ),
        Expectation(
            error: .hunkUnsupported(.wrongSide),
            english: "This action is not available for this part of the diff.",
            vietnamese: "Thao tác này không dùng được cho phần này của diff."
        ),
    ]

    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test(arguments: expectations)
    func englishMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.error.localizedMessage(bundle: languageBundle("en")) == expectation.english)
    }

    @Test(arguments: expectations)
    func vietnameseMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.error.localizedMessage(bundle: languageBundle("vi")) == expectation.vietnamese)
    }
}
