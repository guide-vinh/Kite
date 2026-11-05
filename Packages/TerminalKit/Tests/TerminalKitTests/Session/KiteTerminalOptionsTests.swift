import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `KiteTerminalOptions` (defaults, clamping), `KiteOptionAsMeta` mapping, and the options reaching the session: the
/// view's Option-as-Meta and the engine's scrollback length (T10 test 12).
@MainActor
struct KiteTerminalOptionsTests {
    private nonisolated static let range = KiteTerminalOptions.scrollbackLineRange

    /// Lines fed so that a scrollback of `range.lowerBound` overflows but one of twice that does not.
    private static let fedLines = range.lowerBound + range.lowerBound / 2

    @Test func defaultsAreLeftOptionAndTheDefaultScrollback() {
        #expect(KiteTerminalOptions.default.optionAsMeta == .left)
        #expect(KiteTerminalOptions.default.scrollbackLines == TerminalDefaults.scrollbackLines)
        #expect(KiteTerminalOptions() == .default)
        #expect(Self.range == TerminalDefaults.minScrollbackLines ... TerminalDefaults.maxScrollbackLines)
        #expect(Self.range.contains(TerminalDefaults.scrollbackLines))
        #expect(KiteTerminalOptions.default.scrollsToBottomOnInput)
    }

    /// T12w C: the session applies the scroll-to-bottom-on-input option to its view.
    @Test(arguments: [true, false])
    func viewUsesTheScrollToBottomOnInputSetting(setting: Bool) throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(
            in: directory, options: KiteTerminalOptions(scrollsToBottomOnInput: setting)
        )
        #expect(session.gridView.scrollsToBottomOnInput == setting)
    }

    @Test(arguments: [
        (Int.min, range.lowerBound), (-1, range.lowerBound), (range.lowerBound - 1, range.lowerBound),
        (range.lowerBound, range.lowerBound), (range.upperBound, range.upperBound),
        (range.upperBound + 1, range.upperBound), (Int.max, range.upperBound),
    ])
    func scrollbackIsClamped(requested: Int, expected: Int) {
        #expect(KiteTerminalOptions(scrollbackLines: requested).scrollbackLines == expected)
    }

    @Test func optionAsMetaMapsOneToOne() {
        let mapped = KiteOptionAsMeta.allCases.map(\.coreValue)
        #expect(mapped == [.off, .left, .right, .both])
        #expect(KiteOptionAsMeta.allCases.map(\.rawValue) == OptionAsMeta.allCases.map(\.rawValue))
    }

    @Test(arguments: KiteOptionAsMeta.allCases)
    func viewUsesTheOptionAsMetaSetting(setting: KiteOptionAsMeta) throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(
            in: directory, options: KiteTerminalOptions(optionAsMeta: setting)
        )
        #expect(session.gridView.optionAsMeta == setting.coreValue)
    }

    @Test func engineKeepsTheConfiguredScrollback() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let short = try KiteSessionTestSupport.shellSession(
            in: directory, options: KiteTerminalOptions(scrollbackLines: Self.range.lowerBound)
        )
        let long = try KiteSessionTestSupport.shellSession(
            in: directory, options: KiteTerminalOptions(scrollbackLines: Self.range.lowerBound * 2)
        )
        #expect(Self.scrollbackAfterFeeding(short.engine) == Self.range.lowerBound)
        #expect(Self.scrollbackAfterFeeding(long.engine) > Self.range.lowerBound)
    }

    /// An out-of-range value set after `init` (the property is `var`) is still clamped when the engine is built.
    @Test func outOfRangeScrollbackSetAfterInitIsClampedForTheEngine() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        var options = KiteTerminalOptions()
        options.scrollbackLines = 0
        let session = try KiteSessionTestSupport.shellSession(in: directory, options: options)
        #expect(Self.scrollbackAfterFeeding(session.engine) == Self.range.lowerBound)
    }

    static func scrollbackAfterFeeding(_ engine: TerminalEngine) -> Int {
        let lines = (0 ..< fedLines).map { "line \($0)\r\n" }.joined()
        engine.feed(Array(lines.utf8))
        return engine.scrollbackCount
    }
}
