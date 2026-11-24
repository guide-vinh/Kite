import Foundation
import RenderDiffCore

/// Compares every shared file of two folders, several at a time.
struct FolderComparer: Sendable {
    /// Files compared pixel by pixel; every other file is compared byte by byte (as text).
    static let imageExtensions: Set<String> = ["png"]

    let folderA: URL
    let folderB: URL
    let tolerance: UInt8

    static func names(in folder: URL) throws -> [String] {
        // The underlying error is replaced by one that names the folder.
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { throw RenderDiffError.unreadableFolder(folder.path) }
        return entries.filter { entry in
            // A file whose type cannot be read is left out, like a folder.
            (try? entry.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }.map(\.lastPathComponent)
    }

    func compareAll(_ names: [String]) async -> [String: PairResult] {
        let width = max(1, ProcessInfo.processInfo.activeProcessorCount)
        return await withTaskGroup(of: (String, PairResult).self) { group in
            var pending = names.makeIterator()
            for _ in 0 ..< width {
                guard let name = pending.next() else { break }
                group.addTask { (name, compare(name)) }
            }
            var results: [String: PairResult] = [:]
            while let (name, result) = await group.next() {
                results[name] = result
                if let next = pending.next() {
                    group.addTask { (next, compare(next)) }
                }
            }
            return results
        }
    }

    func compare(_ name: String) -> PairResult {
        // A file that cannot be read is reported as unreadable, not skipped.
        guard let dataA = try? Data(contentsOf: folderA.appending(path: name)),
              let dataB = try? Data(contentsOf: folderB.appending(path: name)) else { return .unreadable }
        if dataA == dataB {
            return .identical
        }
        let fileExtension = (name as NSString).pathExtension.lowercased()
        guard Self.imageExtensions.contains(fileExtension) else { return .textDiffers }
        guard let imageA = ImageLoader.pixels(from: dataA), let imageB = ImageLoader.pixels(from: dataB) else {
            return .unreadable
        }
        guard let comparison = PixelComparer.compare(imageA, imageB, tolerance: tolerance) else {
            return .sizeMismatch(imageA.size, imageB.size)
        }
        guard let box = comparison.box else { return .identical }
        return .imageDiffers(ImageDifference(
            name: name,
            size: imageA.size,
            box: box,
            changedPixels: comparison.changedPixels
        ))
    }
}
