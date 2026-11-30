import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// The engine switch reads the engine at each new session (new tabs only), and the composition root wires SwiftTerm
/// and Kite's own terminal behind it from the stored `terminal.engine` (TE-MIG-01).
@MainActor
struct EngineSwitchingTerminalSessionProviderTests {
    private let swiftTerm = FakeTerminalSessionProvider()
    private let kite = FakeTerminalSessionProvider()
    private let configuration = TerminalConfiguration(
        workingDirectory: FileManager.default.temporaryDirectory,
        shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
        fontName: "Menlo",
        fontSize: 13
    )

    @Test func readsTheEngineAtEachNewSession() {
        let store = FakeSettingsStore()
        let reads = CallRecorder<TerminalEngineChoice>()
        let provider = EngineSwitchingTerminalSessionProvider(swiftTerm: swiftTerm, kite: kite) {
            let engine = store.value(for: AppSettings.terminalEngine)
            reads.record(engine)
            return engine
        }
        #expect(reads.count == 0)
        let first = provider.makeSession(configuration: configuration)
        store.set(.swiftTerm, for: AppSettings.terminalEngine)
        let second = provider.makeSession(configuration: configuration)

        #expect(reads.values == [.kite, .swiftTerm])
        #expect(kite.sessions.map(\.id) == [first.id])
        #expect(swiftTerm.sessions.map(\.id) == [second.id])
        #expect(swiftTerm.configurations == [configuration])
        #expect(kite.configurations == [configuration])
    }

    /// A running session is untouched by the switch: it stays the Kite provider's session, started once.
    @Test func switchingDoesNotTouchRunningSessions() throws {
        let store = FakeSettingsStore()
        store.set(.kite, for: AppSettings.terminalEngine)
        let provider = EngineSwitchingTerminalSessionProvider(swiftTerm: swiftTerm, kite: kite) {
            store.value(for: AppSettings.terminalEngine)
        }
        let running = provider.makeSession(configuration: configuration)
        try running.start()
        store.set(.swiftTerm, for: AppSettings.terminalEngine)
        _ = provider.makeSession(configuration: configuration)
        let kiteSession = try #require(kite.sessions.first)
        #expect(kiteSession.id == running.id)
        #expect(kiteSession.startCount == 1)
        #expect(kiteSession.terminateCount == 0)
        #expect(kite.sessions.count == 1)
        #expect(swiftTerm.sessions.count == 1)
    }

    /// The app's provider builds a Kite session by default (G1) and a SwiftTerm session once `terminal.engine` is
    /// `.swiftTerm` (nothing is started; under tests the store is in memory).
    @Test func appEnvironmentBuildsBothEnginesFromTheStoredValue() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        let provider = environment.terminalSessionProvider
        #expect(provider.makeSession(configuration: configuration) is KiteTerminalSession)

        environment.settingsStore.set(.swiftTerm, for: AppSettings.terminalEngine)
        #expect(provider.makeSession(configuration: configuration) is SwiftTermSession)

        environment.settingsStore.set(.kite, for: AppSettings.terminalEngine)
        #expect(provider.makeSession(configuration: configuration) is KiteTerminalSession)
    }

    /// The Settings view model and the provider share the store: the toggle decides the next tab's engine.
    @Test func settingsToggleDecidesTheNextSession() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        #expect(environment.terminalEngineSettings.usesKiteTerminal == true)
        environment.terminalEngineSettings.usesKiteTerminal = false
        #expect(environment.terminalSessionProvider.makeSession(configuration: configuration) is SwiftTermSession)
        environment.terminalEngineSettings.usesKiteTerminal = true
        #expect(environment.terminalSessionProvider.makeSession(configuration: configuration) is KiteTerminalSession)
    }
}
