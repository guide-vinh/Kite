import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// `KiteTerminalSessionProvider` reads `options()` for every new session (T10 test 12): a Settings change applies to
/// the next tab, and sessions already made keep theirs.
@MainActor
struct KiteTerminalSessionProviderTests {
    private final class OptionsSource {
        var options: KiteTerminalOptions
        private(set) var reads = 0

        init(_ options: KiteTerminalOptions) {
            self.options = options
        }

        func read() -> KiteTerminalOptions {
            reads += 1
            return options
        }
    }

    private static let range = KiteTerminalOptions.scrollbackLineRange

    @Test func optionsAreReadForEachNewSession() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let source = OptionsSource(KiteTerminalOptions(optionAsMeta: .right, scrollbackLines: Self.range.lowerBound))
        let provider = KiteTerminalSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            options: { source.read() }
        )
        #expect(source.reads == 0)

        let first = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(source.reads == 1)
        source.options = KiteTerminalOptions(optionAsMeta: .off, scrollbackLines: Self.range.lowerBound * 2)
        let second = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(source.reads == 2)

        #expect(first.gridView.optionAsMeta == .right)
        #expect(second.gridView.optionAsMeta == .off)
        #expect(KiteTerminalOptionsTests.scrollbackAfterFeeding(first.engine) == Self.range.lowerBound)
        #expect(KiteTerminalOptionsTests.scrollbackAfterFeeding(second.engine) > Self.range.lowerBound)
        #expect(first.id != second.id)
        #expect(first.exitStatus == nil)
        let view = first.view as? TerminalGridView
        #expect(view === first.gridView)
    }

    /// AUDIT3 ST11: with shared key options, an open session's next key uses the new Option as Meta and scroll to
    /// bottom on input, not the values its options had when it started.
    @Test func openSessionsReadTheSharedKeyOptionsAtEachKey() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let keyOptions = TerminalKeyOptions(optionAsMeta: .left, scrollsToBottomOnInput: true)
        let provider = KiteTerminalSessionProvider(
            loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"),
            options: { KiteTerminalOptions(optionAsMeta: .left) },
            keyOptions: keyOptions
        )
        let session = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(session.gridView.keyEncodingOptions().optionAsMeta == .left)
        keyOptions.optionAsMeta = .right
        keyOptions.scrollsToBottomOnInput = false
        #expect(session.gridView.keyEncodingOptions().optionAsMeta == .right)
        #expect(session.gridView.keyOptions?.scrollsToBottomOnInput == false)
    }

    /// IDLEWIN: `pasteboardName` reaches every session's grid view (Copy and Paste); without it, the general one.
    @Test func sessionsUseTheNamedPasteboard() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let loggers = LoggerFactory(subsystem: "TerminalKitTests")
        let name = "kite-test-terminal-clipboard-\(UUID().uuidString)"
        let named = KiteTerminalSessionProvider(loggerFactory: loggers, pasteboardName: name)
        let session = try #require(named.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(session.gridView.pasteboard.name.rawValue == name)
        let plain = KiteTerminalSessionProvider(loggerFactory: loggers)
        let general = try #require(plain.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(general.gridView.pasteboard.name == NSPasteboard.general.name)
    }

    @Test func defaultOptionsAreTheDocumentedDefaults() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let provider = KiteTerminalSessionProvider(loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"))
        let session = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        #expect(session.gridView.optionAsMeta == KiteOptionAsMeta.left.coreValue)
        #expect(session.title == configuration.shellEnvironment.shell?.lastPathComponent)
    }
}
