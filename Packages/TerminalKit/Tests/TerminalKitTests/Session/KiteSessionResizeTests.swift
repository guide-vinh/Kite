import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The view's grid reaches the PTY (`TIOCSWINSZ`): `stty size` in the shell reports it at the start, after a frame
/// change and after a zoom (T10 test 2). A grid from an empty frame never reaches the PTY.
@MainActor
struct KiteSessionResizeTests {
    private static let largerSize = NSSize(width: 1200, height: 600)
    private static let zoomedFontSize: Double = 24

    /// Runs `stty size` into a fresh file and returns what it printed ("rows columns").
    private static func sttySize(of session: KiteTerminalSession, in directory: URL) async throws -> String {
        let file = directory.appending(path: "size-\(UUID().uuidString)")
        let path = try TerminalTestSupport.physicalPath(of: directory) + "/" + file.lastPathComponent
        KiteSessionTestSupport.type("stty size > '\(path).tmp' && mv '\(path).tmp' '\(path)'", into: session)
        let written = try await TerminalTestSupport.waitUntil {
            FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        }
        try #require(written)
        return try String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func engineGrid(of session: KiteTerminalSession) -> String {
        let grid = session.engine.gridSize
        return "\(grid.rows) \(grid.columns)"
    }

    @Test func shellSeesTheViewGridAfterFrameChangeAndZoom() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        session.gridView.setFrameSize(KiteSessionTestSupport.viewSize)
        try await KiteSessionTestSupport.startAndWait(session)

        let initial = Self.engineGrid(of: session)
        #expect(try await Self.sttySize(of: session, in: directory) == initial)

        session.gridView.setFrameSize(Self.largerSize)
        let larger = Self.engineGrid(of: session)
        #expect(larger != initial)
        #expect(try await Self.sttySize(of: session, in: directory) == larger)

        session.apply(fontName: TerminalTestSupport.missingFontName, size: Self.zoomedFontSize)
        let zoomed = Self.engineGrid(of: session)
        #expect(zoomed != larger)
        #expect(try await Self.sttySize(of: session, in: directory) == zoomed)
    }

    /// Without a frame the spawn uses the named 80 × 24 default, and a zero frame later sends nothing.
    @Test func sessionWithoutFrameStartsAtTheDefaultGrid() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        try await KiteSessionTestSupport.startAndWait(session)
        let expected = "\(KiteTerminalDefaults.rows) \(KiteTerminalDefaults.columns)"
        #expect(try await Self.sttySize(of: session, in: directory) == expected)

        session.gridView.setFrameSize(.zero)
        #expect(try await Self.sttySize(of: session, in: directory) == expected)
    }
}
