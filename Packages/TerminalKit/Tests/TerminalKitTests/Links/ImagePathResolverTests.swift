import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// G11 (FR-TERM-100/101): `TerminalImagePathResolver` finds a printed image path under a (fake) home for `~/`, in the
/// shell's folder before the project root, outside the project, through a symlink, and reports a missing file where
/// it would be; `TerminalPrintedImages` lists the existing images a tab printed in order, each once at its last
/// printing. Temp folders only.
@MainActor
final class ImagePathResolverTests {
    let root: URL
    let home: URL
    let shell: URL
    let project: URL

    init() throws {
        root = try TerminalTestSupport.makeTemporaryDirectory().resolvingSymlinksInPath()
        home = root.appending(path: "home", directoryHint: .isDirectory)
        shell = root.appending(path: "shell", directoryHint: .isDirectory)
        project = root.appending(path: "project", directoryHint: .isDirectory)
        for folder in [home.appending(path: "Desktop"), shell.appending(path: "out"), project.appending(path: "out")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for file in [
            home.appending(path: "Desktop/a.png"), shell.appending(path: "out/s.png"),
            project.appending(path: "out/s.png"), project.appending(path: "out/p.png"),
            project.appending(path: "notes.txt"),
        ] {
            try Data([1]).write(to: file)
        }
        try FileManager.default.createSymbolicLink(
            at: project.appending(path: "link.png"), withDestinationURL: project.appending(path: "out/p.png")
        )
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: root)
    }

    private var folders: TerminalImagePathResolver.Folders {
        .init(shellFolder: shell, projectRoot: project.path(percentEncoded: false), home: home)
    }

    private func resolve(_ text: String) throws -> TerminalImagePathResolver.Resolution? {
        let image = try #require(TerminalImagePathDetector.paths(in: Self.cells(text)).first)
        return TerminalImagePathResolver.resolve(image, in: folders)
    }

    @Test func tildeIsTheHomeFolder() throws {
        let found = try #require(try resolve("~/Desktop/a.png"))
        #expect(found.fileURL == home.appending(path: "Desktop/a.png") && found.fileExists)
    }

    @Test func relativeTriesTheShellFolderFirstThenTheProject() throws {
        #expect(try resolve("out/s.png")?.fileURL == shell.appending(path: "out/s.png"))
        #expect(try resolve("out/p.png")?.fileURL == project.appending(path: "out/p.png"))
    }

    @Test func absoluteOutsideTheProjectAndThroughASymlink() throws {
        #expect(try resolve(home.path() + "Desktop/a.png")?.fileExists == true)
        #expect(try resolve("link.png")?.fileURL == project.appending(path: "out/p.png"))
    }

    @Test func missingIsReportedWhereItWouldBeButAJoinedGuessIsNot() throws {
        let missing = try #require(try resolve("out/gone.png"))
        #expect(missing.fileExists == false && missing.fileURL == shell.appending(path: "out/gone.png"))
        #expect(missing.candidate.kind == .plain)
        let spaced = try #require(TerminalImagePathDetector.paths(in: Self.cells("/no such/x.png")).first)
        let onFolder = try #require(spaced.covering(TerminalTextPosition(line: 0, column: 2)))
        #expect(TerminalImagePathResolver.resolve(onFolder, in: folders) == nil)
    }

    @Test func aFolderOrAnotherFileIsNotAnImage() {
        #expect(TerminalImagePathResolver.existingImage(at: project.appending(path: "out").path()) == nil)
        #expect(TerminalImagePathResolver.existingImage(at: project.appending(path: "notes.txt").path()) == nil)
    }

    @Test func printedImagesInOrderEachOnceAtItsLastPrinting() async {
        let text = """
        Saved ~/Desktop/a.png
        then out/p.png and out/gone.png
        again ~/Desktop/a.png
        """
        let files = await TerminalPrintedImages.files(
            in: text, folders: .init(shellFolder: nil, projectRoot: project, home: home)
        )
        #expect(files == [project.appending(path: "out/p.png"), home.appending(path: "Desktop/a.png")])
    }

    @Test func printedImagesKeepTheNewest() throws {
        let count = TerminalKitLimits.maxPrintedImages + 3
        let folder = project.appending(path: "many", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var paths: [TerminalImagePath] = []
        for index in 0 ..< count {
            try Data([1]).write(to: folder.appending(path: "\(index).png"))
            paths.append(TerminalImagePath(candidates: [.init(path: "many/\(index).png", cellRanges: [])]))
        }
        let files = TerminalPrintedImages.resolve(paths, in: .init(shellFolder: nil, projectRoot: project, home: home))
        #expect(files.count == TerminalKitLimits.maxPrintedImages)
        #expect(files.first == folder.appending(path: "3.png") && files.last == folder
            .appending(path: "\(count - 1).png"))
    }

    private static func cells(_ text: String) -> [TerminalTextCell] {
        text.unicodeScalars.enumerated().map { offset, scalar in
            TerminalTextCell(line: 0, column: offset, end: offset + 1, scalars: [scalar])
        }
    }
}
