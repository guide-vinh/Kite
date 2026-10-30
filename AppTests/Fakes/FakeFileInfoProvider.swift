import CoreKit
import Foundation
@testable import Kite

/// `FileInfoProviding` over preset infos; any other URL fails with `.unreadable`.
struct FakeFileInfoProvider: FileInfoProviding {
    var infos: [URL: FileInfo] = [:]

    func info(for url: URL) async throws(FileInfoError) -> FileInfo {
        guard let info = infos[url] else {
            throw .unreadable(path: url.path(percentEncoded: false))
        }
        return info
    }
}
