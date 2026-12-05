import CoreKit
import Foundation
@testable import Kite
import os
@testable import TerminalKit
import Testing

/// TE-MIG-05 migration: a user whose stored `terminal.engine` still names the removed engine lands on Kite's terminal
/// with no error. Nothing reads the key any more, so the stale value is ignored: reading the terminal settings reports
/// no failure, and the provider built the way `AppEnvironment` builds it makes a `KiteTerminalSession`. Both forms a
/// past build could have left are covered: the JSON the settings store wrote, and a plain string.
@MainActor
struct StoredLegacyEngineMigrationTests {
    /// The key and value the engine switch stored before TE-MIG-05.
    private static let legacyKey = "terminal.engine"
    private static let legacyValue = "swiftTerm"

    enum StoredForm: CaseIterable, Sendable {
        case json
        case plainString
    }

    @Test(arguments: StoredForm.allCases)
    func staleEngineValueIsIgnoredAndTheTerminalIsKite(form: StoredForm) throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        switch form {
        case .json:
            suite.defaults.set(Data("\"\(Self.legacyValue)\"".utf8), forKey: Self.legacyKey)
        case .plainString:
            suite.defaults.set(Self.legacyValue, forKey: Self.legacyKey)
        }
        let failures = OSAllocatedUnfairLock<[String]>(initialState: [])
        let logger = Logger(subsystem: "kite.tests", category: "StoredLegacyEngineMigrationTests")
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: logger) { error in
            failures.withLock { $0.append(error.localizedDescription) }
        }

        readEveryTerminalSetting(store)
        let provider = AppEnvironment.terminalSessionProvider(
            store: store, loggers: LoggerFactory(subsystem: "kite.tests"),
            linkRouter: TerminalEditorLinkRouter(logger: logger),
            live: (
                TerminalScrollbackLength(lines: store.value(for: AppSettings.terminalScrollbackLines)),
                TerminalKeyOptions(store: store)
            ),
            program: nil
        )
        let session = provider.makeSession(configuration: TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        ))

        #expect(session is KiteTerminalSession)
        #expect(failures.withLock { $0 }.isEmpty, "settings failures: \(failures.withLock { $0 })")
        #expect(suite.defaults.object(forKey: Self.legacyKey) != nil, "the stale value is left alone, not rewritten")
    }

    /// The settings the terminal and its Settings section read.
    private func readEveryTerminalSetting(_ store: any SettingsStore) {
        _ = KiteTerminalOptions(store: store)
        _ = TerminalInputBehavior(store: store)
        _ = TerminalEngineSettingsViewModel(store: store)
        _ = store.value(for: AppSettings.terminalTheme)
        _ = store.value(for: AppSettings.terminalFontName)
        _ = store.value(for: AppSettings.terminalFontSize)
        _ = store.value(for: AppSettings.terminalCopiesOnSelect)
        _ = store.value(for: AppSettings.terminalCursorShape)
        _ = store.value(for: AppSettings.terminalCursorBlinks)
        _ = store.value(for: AppSettings.terminalShellIntegration)
        _ = store.value(for: AppSettings.terminalNewTabFolder)
        _ = store.value(for: AppSettings.terminalRestoresScrollback)
    }
}
