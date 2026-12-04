import Foundation
@testable import Kite

/// `ChatImageStoring` in memory (CHATIMAGE): each save returns `<folder>/image-<n>.<ext>` without writing, and records
/// the data; `failsSaving` makes every save throw.
actor FakeChatImageStore: ChatImageStoring {
    struct SaveFailed: Error {}

    let folder = URL(filePath: "/private/tmp/kite tests/Ảnh", directoryHint: .isDirectory)
    private(set) var saved: [(Data, ChatImageFormat)] = []
    private(set) var cleanups = 0
    private var failsSaving = false

    func setFailsSaving(_ fails: Bool) {
        failsSaving = fails
    }

    func save(_ data: Data, format: ChatImageFormat) async throws -> URL {
        guard !failsSaving else {
            throw SaveFailed()
        }
        saved.append((data, format))
        return folder.appendingPathComponent("image-\(saved.count)").appendingPathExtension(format.fileExtension)
    }

    func removeExpired() async {
        cleanups += 1
    }
}
