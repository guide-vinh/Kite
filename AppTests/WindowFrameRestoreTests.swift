import CoreGraphics
import CoreKit
import Foundation
@testable import Kite
import Testing

/// STATEFIX: a project window's frame is part of its record (`ProjectWindowRecord.frame`), written on a move or resize,
/// kept while the app quits, carried through the launch restore, and put back only on a screen that is still there
/// (`WindowFrame.placed`). Neutral folder names.
@MainActor
struct WindowFrameRestoreTests {
    private static let north = URL(filePath: "/projects/north", directoryHint: .isDirectory)
    private static let minimum = CGSize(width: 600, height: 400)
    /// A main screen 1440 × 875 visible, and a second one to its right.
    private static let main = CGRect(x: 0, y: 25, width: 1440, height: 875)
    private static let second = CGRect(x: 1440, y: 0, width: 1920, height: 1055)

    @Test func theFrameRoundTripsAndIsLeftOutUntilKnown() throws {
        let frame = WindowFrame(CGRect(x: 1500, y: 80, width: 1000, height: 700))
        let record = ProjectWindowRecord(projects: [Self.north], frame: frame)
        let decoded = try JSONDecoder().decode(ProjectWindowRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded.frame == frame)

        let plain = ProjectWindowRecord(projects: [Self.north])
        let text = try String(decoding: JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!text.contains("frame"), "records of earlier builds stay byte-identical")
        #expect(try JSONDecoder().decode(ProjectWindowRecord.self, from: Data(text.utf8)).frame == nil)
    }

    @Test func aDamagedFrameReadsAsNoneAndKeepsTheWindow() throws {
        let id = ProjectWindowID()
        let earlier = try String(
            decoding: JSONEncoder().encode(ProjectWindowRecord(id: id, projects: [Self.north])),
            as: UTF8.self
        )
        let damaged = earlier.replacingOccurrences(of: "}", with: #","frame":{"x":"wide"}}"#, options: .backwards)
        let record = try JSONDecoder().decode(ProjectWindowRecord.self, from: Data(damaged.utf8))
        #expect(record.id == id && record.frame == nil)
    }

    @Test func movesArePersistedButNotWhileQuitting() {
        let store = FakeSettingsStore()
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger)
        let id = windows.makeWindow(with: Self.north)
        let first = WindowFrame(CGRect(x: 100, y: 100, width: 900, height: 600))
        windows.setFrame(first, in: id)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.frame == first)

        windows.prepareForTermination()
        windows.setFrame(WindowFrame(CGRect(x: 0, y: 0, width: 600, height: 400)), in: id) // Closing as it quits.
        #expect(store.value(for: AppSettings.projectWindows)?.first?.frame == first, "kept for the relaunch")
    }

    @Test func theLaunchRestoreKeepsTheFrame() async {
        let id = ProjectWindowID()
        let frame = WindowFrame(CGRect(x: 1500, y: 80, width: 1000, height: 700))
        let stored = ProjectWindowRecord(id: id, projects: [Self.north], frame: frame)
        let windows = ProjectWindowsModel(store: FakeSettingsStore(), logger: WorkspaceFixture.logger) { [stored] }
        await windows.restoreIfNeeded()
        #expect(windows.record(for: id)?.frame == frame)
    }

    @Test func aFrameOnAScreenThatIsThereComesBackAsItWas() {
        let onSecond = CGRect(x: 1600, y: 100, width: 1200, height: 800)
        #expect(WindowFrame(onSecond).placed(on: [Self.main, Self.second], minimum: Self.minimum) == onSecond)
    }

    @Test func aFrameOnAnUnpluggedScreenIsNotUsed() {
        let onSecond = WindowFrame(CGRect(x: 1600, y: 100, width: 1200, height: 800))
        #expect(onSecond.placed(on: [Self.main], minimum: Self.minimum) == nil, "the system places the window")
    }

    @Test func aFrameHalfOffItsScreenMovesWhollyOntoIt() throws {
        let hanging = WindowFrame(CGRect(x: 1000, y: -300, width: 900, height: 700))
        let placed = try #require(hanging.placed(on: [Self.main], minimum: Self.minimum))
        #expect(Self.main.contains(placed))
        #expect(placed.size == CGSize(width: 900, height: 700))
    }

    @Test func aFrameLargerThanItsScreenShrinksToIt() throws {
        let huge = WindowFrame(CGRect(x: 0, y: 0, width: 3000, height: 2000))
        let placed = try #require(huge.placed(on: [Self.main], minimum: Self.minimum))
        #expect(placed == Self.main)
    }

    @Test(arguments: [CGRect(x: 0, y: 0, width: 0, height: 700), CGRect(x: 10, y: 10, width: 900, height: 0)])
    func anEmptyFrameIsNotUsed(rect: CGRect) {
        #expect(WindowFrame(rect).placed(on: [Self.main], minimum: Self.minimum) == nil)
    }

    @Test func aTinyFrameGrowsToTheMinimum() throws {
        let tiny = WindowFrame(CGRect(x: 100, y: 100, width: 100, height: 50))
        let placed = try #require(tiny.placed(on: [Self.main], minimum: Self.minimum))
        #expect(placed.size == Self.minimum)
    }
}
