import CoreKit
import EditorKit
import Foundation

/// Counts the conflict regions (`<<<<<<<` … `>>>>>>>`) left in a file on disk, off the main thread: Mark resolved asks
/// first while some remain (review B-m7). A file that cannot be read as text (binary, too large, gone) counts none, so
/// it is marked as before.
struct ConflictRegionCounter: Sendable {
    let text: any TextFileServicing

    func regions(in url: URL) async -> Int {
        do throws(TextFileError) {
            guard case let .text(snapshot) = try await text.load(url, limits: Limits.textFiles),
                  snapshot.readOnlyReason != .tooLargeToEdit
            else {
                return 0
            }
            return ConflictDiffBuilder.regionCount(text: snapshot.text)
        } catch {
            return 0 // Unreadable: git decides, as the row's action always did; the diff tab shows why it cannot read.
        }
    }
}
