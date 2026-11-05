import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Find in Files popup's preview over a fake text file service: what it reads, what it refuses to read, its
/// notices and its cache of the last file.
@MainActor
struct FindPreviewViewModelTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let swiftFile = root.appending(path: "Sources/a.swift", directoryHint: .notDirectory)
    private static let text = (1 ... 20).map { "let value\($0) = \($0)" }.joined(separator: "\n")

    private static func match(_ path: String = "Sources/a.swift", line: Int = 10) -> ContentSearchMatch {
        ContentSearchMatch(
            relativePath: path, line: line, column: 5, lineText: "let value\(line) = \(line)", matchRanges: [4 ..< 9]
        )
    }

    private func makePreview(_ service: FakeTextFileService) -> FindPreviewViewModel {
        FindPreviewViewModel(projectRoot: Self.root, service: service, logger: WorkspaceFixture.logger, contextLines: 2)
    }

    private func excerpt(_ preview: FindPreviewViewModel) -> FindPreviewExcerpt? {
        if case let .excerpt(excerpt) = preview.state {
            return excerpt
        }
        return nil
    }

    @Test func showsTheContextLinesAroundTheMatchWithSyntaxTokens() async throws {
        let service = FakeTextFileService()
        service.setText(Self.text, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        let preview = makePreview(service)
        await preview.show(Self.match()).value
        let excerpt = try #require(excerpt(preview))
        #expect(excerpt.lines.map(\.number) == [8, 9, 10, 11, 12])
        #expect(excerpt.matchLine == 10)
        #expect(excerpt.matchRanges == [4 ..< 9])
        #expect(excerpt.lines[2].tokens.first?.role == .keyword)
        #expect(service.loads == [Self.swiftFile])
    }

    @Test func aFileAboveTheEditableSizeShowsWithoutColours() async throws {
        let service = FakeTextFileService()
        service.setText(
            Self.text, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1),
            readOnlyReason: .tooLargeToEdit
        )
        let preview = makePreview(service)
        await preview.show(Self.match()).value
        let excerpt = try #require(excerpt(preview))
        // Outside `#expect`: its macro rejects this key path.
        let isPlain = excerpt.lines.allSatisfy(\.tokens.isEmpty)
        #expect(isPlain)
    }

    @Test func sensitiveFilesAndPathsOutsideTheProjectAreNeverRead() async {
        let service = FakeTextFileService()
        let preview = makePreview(service)
        for path in [".env", "config/.env.local", "keys/.ssh/id_ed25519", "login.keychain-db", "../outside.swift"] {
            await preview.show(Self.match(path)).value
            #expect(preview.state == .notice(.unavailable), "\(path)")
        }
        #expect(service.loads.isEmpty)
    }

    @Test func binaryTooLargeAndUnreadableFilesShowNotices() async {
        let service = FakeTextFileService()
        let preview = makePreview(service)
        service.setLoad(.success(.binary(size: 10)), for: Self.swiftFile)
        await preview.show(Self.match()).value
        #expect(preview.state == .notice(.binary))
        service.setLoad(.success(.tooLarge(size: Limits.maxLoadableFileSize + 1)), for: Self.swiftFile)
        await preview.show(Self.match()).value
        #expect(preview.state == .notice(.tooLarge))
        let error = TextFileError.permissionDenied(path: Self.swiftFile.path(percentEncoded: false))
        service.setLoad(.failure(error), for: Self.swiftFile)
        await preview.show(Self.match()).value
        #expect(preview.state == .notice(.failed(reason: error.localizedDescription)))
    }

    @Test func aMatchLineNoLongerInTheFileSaysTheFileChanged() async {
        let service = FakeTextFileService()
        service.setText("one\ntwo", at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        let preview = makePreview(service)
        await preview.show(Self.match(line: 10)).value
        #expect(preview.state == .notice(.lineGone))
    }

    @Test func noSelectionShowsItsNotice() async {
        let service = FakeTextFileService()
        service.setText(Self.text, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        let preview = makePreview(service)
        await preview.show(Self.match()).value
        await preview.show(nil).value
        #expect(preview.state == .notice(.noSelection))
    }

    /// Moving over one file's matches reads it once; a match whose line text no longer agrees reads it again.
    @Test func theLastFileIsReusedWhileItsLinesStillAgree() async throws {
        let service = FakeTextFileService()
        service.setText(Self.text, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        let preview = makePreview(service)
        await preview.show(Self.match(line: 3)).value
        await preview.show(Self.match(line: 15)).value
        #expect(try #require(excerpt(preview)).lines.map(\.number) == [13, 14, 15, 16, 17])
        #expect(service.loads.count == 1)
        let stale = ContentSearchMatch(
            relativePath: "Sources/a.swift", line: 15, column: 1, lineText: "changed", matchRanges: [0 ..< 7]
        )
        await preview.show(stale).value
        #expect(service.loads.count == 2)
    }

    /// A newer selection wins over a read still in flight.
    @Test func aNewerSelectionReplacesAPendingRead() async throws {
        let service = FakeTextFileService()
        let other = Self.root.appending(path: "b.swift", directoryHint: .notDirectory)
        service.setText(Self.text, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        service.setText(Self.text, at: other, fingerprint: FakeTextFileService.fingerprint(2))
        service.hold(Self.swiftFile)
        let preview = makePreview(service)
        let first = preview.show(Self.match())
        await preview.show(Self.match("b.swift", line: 4)).value
        service.releaseLoads()
        await first.value
        let excerpt = try #require(excerpt(preview))
        #expect(excerpt.relativePath == "b.swift")
        #expect(excerpt.matchLine == 4)
    }
}
