import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Get Info card rows match the Kite Sky design: files show Size and Modified, folders Kind and Modified.
struct FileDetailRowsTests {
    private let home = URL(filePath: "/home/user", directoryHint: .isDirectory)
    private let utc = TimeZone(identifier: "UTC") ?? .gmt
    /// 2026-10-30 15:00:00 UTC.
    private let now = Date(timeIntervalSince1970: 1_793_372_400)
    /// 2026-10-30 10:42:00 UTC.
    private let modified = Date(timeIntervalSince1970: 1_793_356_920)

    private func detail(_ path: String, isDirectory: Bool, size: Int64, date: Date?) -> FileDetail {
        let info = FileInfo(
            url: URL(filePath: path, directoryHint: isDirectory ? .isDirectory : .notDirectory),
            isDirectory: isDirectory,
            size: size,
            modificationDate: date
        )
        return FileDetail(info: info, locale: Locale(identifier: "en_GB"), home: home, now: now, timeZone: utc)
    }

    @Test func fileRowsAreSizeThenModified() {
        let rows = detail("/home/user/Kite/project.yml", isDirectory: false, size: 1842, date: modified).rows
        #expect(rows.map(\.key) == [.size, .modified])
        // The existing byte-count helper (Finder's file style) rounds to whole kB; the design's
        // "1.8 KB (1,842 bytes)" is not what it produces.
        #expect(rows.first?.value == "2 kB")
        #expect(rows.last?.value.hasPrefix("Today") == true)
        #expect(rows.last?.value.hasSuffix("10:42") == true)
    }

    @Test func fileRowsLeaveOutKindEvenWhenKnown() {
        let file = detail("/home/user/Kite/notes.txt", isDirectory: false, size: 10, date: nil)
        #expect(file.kind != nil)
        #expect(file.rows.map(\.key) == [.size])
    }

    @Test func folderRowsAreKindThenModified() {
        let rows = detail("/home/user/Kite/Sources", isDirectory: true, size: 4096, date: modified).rows
        #expect(rows.map(\.key) == [.kind, .modified])
        #expect(rows.first?.value == String(localized: "detail.folder", table: "Workspace"))
    }

    @Test func unknownModificationDateIsLeftOut() {
        let rows = detail("/home/user/Kite/Sources", isDirectory: true, size: 0, date: nil).rows
        #expect(rows.map(\.key) == [.kind])
    }
}
