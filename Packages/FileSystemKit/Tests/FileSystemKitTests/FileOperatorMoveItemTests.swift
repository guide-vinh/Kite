import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `moveItem(_:to:root:)` (TREEMULTI-A, Undo of Move to Trash puts items back with it) on real temporary folders:
/// `<temp>/project` is the root, `<temp>/trash` stands for the Trash (outside the root). No call reaches the real
/// Trash.
struct FileOperatorMoveItemTests {
    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    private func makeOperator() -> FileManagerFileOperator {
        FileManagerFileOperator(loggerFactory: loggerFactory, trash: TrashRecorder().trash)
    }

    private func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    @Test func putsAnItemFromOutsideTheRootBackAtItsOldPlace() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("project")
        _ = try temp.makeDirectory("project/src")
        _ = try temp.makeDirectory("trash")
        let trashed = try temp.makeFile("trash/a b ü.txt", contents: "body")
        let folder = try temp.makeDirectory("trash/pack")
        _ = try temp.makeFile("trash/pack/inner.txt", contents: "in")
        let place = root.appending(path: "src/a b ü.txt", directoryHint: .notDirectory)
        let moved = try await makeOperator().moveItem(trashed, to: place, root: root)
        #expect(moved == place)
        #expect(try read(place) == "body")
        #expect(!FileManager.default.fileExists(atPath: trashed.path(percentEncoded: false)))
        let folderPlace = root.appending(path: "pack", directoryHint: .isDirectory)
        try await makeOperator().moveItem(folder, to: folderPlace, root: root)
        #expect(try read(folderPlace.appending(path: "inner.txt")) == "in")
    }

    @Test func refusesAnOccupiedPlaceAndLeavesBothItems() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("project")
        _ = try temp.makeDirectory("trash")
        let created = try temp.makeFile("project/a.txt", contents: "created since")
        let trashed = try temp.makeFile("trash/a.txt", contents: "trashed")
        await #expect(throws: FileSystemError.nameTaken(created)) {
            try await makeOperator().moveItem(trashed, to: created, root: root)
        }
        #expect(try read(created) == "created since")
        #expect(try read(trashed) == "trashed")
        let folder = try temp.makeDirectory("project/taken")
        await #expect(throws: FileSystemError.nameTaken(folder)) {
            try await makeOperator().moveItem(trashed, to: folder, root: root)
        }
        #expect(try read(trashed) == "trashed")
    }

    @Test func refusesAPlaceOutsideTheRootAndTheRootItself() async throws {
        let temp = try TemporaryDirectory()
        defer { temp.remove() }
        let root = try temp.makeDirectory("project")
        let item = try temp.makeFile("project/a.txt", contents: "a")
        let outside = temp.url.appending(path: "sibling.txt", directoryHint: .notDirectory)
        await #expect(throws: FileSystemError.outsideProject(temp.url)) {
            try await makeOperator().moveItem(item, to: outside, root: root)
        }
        #expect(try read(item) == "a")
        let elsewhere = temp.url.appending(path: "elsewhere", directoryHint: .isDirectory)
        await #expect(throws: FileSystemError.projectRootNotModifiable(root)) {
            try await makeOperator().moveItem(root, to: elsewhere, root: root)
        }
    }
}
