import AppKit
import CoreKit
import Foundation
@testable import TerminalUI
import Testing

/// `TerminalSurface` with a fake provider and host: start, failed starts, exit, restart, terminate, appearance.
@MainActor
struct TerminalSurfaceTests {
    private let provider = SurfaceFakeProvider()
    private let host = SurfaceFakeHost()
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("surface", isDirectory: true)

    private func makeSurface() -> TerminalSurface {
        var configuration = TerminalEmbedConfiguration(loggerSubsystem: "test.surface", workingDirectory: folder)
        configuration.projectRoot = folder
        return TerminalSurface(configuration: configuration, host: host, sessionProvider: provider)
    }

    @Test func startShowsAndStartsASessionConfiguredByTheHost() throws {
        host.shellIntegration = .failure(.scriptUnavailable("zsh"))
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh, launch: TerminalSurfaceLaunch(startupCommand: "claude"))

        let session = try #require(provider.sessions.first)
        #expect(surface.session === session)
        #expect(surface.hostedView === session.view)
        #expect(surface.error == nil)
        #expect(surface.exitStatus == nil)
        #expect(session.startCount == 1)
        let configuration = try #require(session.configuration)
        #expect(configuration.workingDirectory == folder)
        #expect(configuration.projectRoot == folder)
        #expect(configuration.fontName == "Menlo")
        #expect(configuration.fontSize == 12)
        #expect(configuration.startupCommand == "claude")
        #expect(configuration.shellIntegration == nil)
        #expect(configuration.shellIntegrationFailure == .scriptUnavailable("zsh"))
        session.title = "zsh — ~/surface"
        #expect(surface.title == "zsh — ~/surface")
    }

    @Test func startWaitsForTheHostsEnvironment() async {
        host.environment = nil
        let surface = makeSurface()
        surface.start()
        #expect(await waitUntil { host.environmentRequests == 1 })
        #expect(provider.sessions.isEmpty)

        host.environment = SurfaceFakeHost.zsh
        #expect(await waitUntil { surface.session != nil })
        #expect(provider.sessions.count == 1)
    }

    @Test func terminateDropsAStartStillWaitingForTheEnvironment() async throws {
        host.environment = nil
        let surface = makeSurface()
        surface.start()
        #expect(await waitUntil { host.environmentRequests == 1 })
        surface.terminate()
        host.environment = SurfaceFakeHost.zsh
        try await Task.sleep(for: .milliseconds(50))
        #expect(provider.sessions.isEmpty)
    }

    @Test func noUsableShellShowsTheErrorAndMakesNoSession() {
        let surface = makeSurface()
        var failures: [TerminalPanelError] = []
        surface.onFailure = { failures.append($0) }
        var launchRead = false
        let noShell = ShellEnvironment(shell: nil, variables: [:], source: .fallback(.noUsableShell))

        surface.start(in: noShell, launch: {
            launchRead = true
            return TerminalSurfaceLaunch()
        }())

        #expect(provider.sessions.isEmpty)
        #expect(surface.session == nil)
        #expect(surface.error == .start(.noUsableShell))
        #expect(failures == [.start(.noUsableShell)])
        #expect(!launchRead, "the launch is read only once a shell exists")
        #expect(!surface.title.hasPrefix("terminal."))
    }

    @Test func aViewThatIsNotAnNSViewIsNotStarted() throws {
        provider.queued = [SurfaceFakeSession(view: NSObject())]
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh)

        let session = try #require(provider.sessions.first)
        #expect(session.startCount == 0)
        #expect(surface.session == nil)
        #expect(surface.hostedView == nil)
        #expect(surface.error == .unsupportedView)
    }

    @Test func aFailedStartShowsTheError() throws {
        let session = SurfaceFakeSession()
        session.startError = .workingDirectoryMissing(folder)
        provider.queued = [session]
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh)

        #expect(session.startCount == 1)
        #expect(surface.session == nil)
        #expect(surface.hostedView == nil)
        #expect(surface.error == .start(.workingDirectoryMissing(folder)))
    }

    @Test func exitIsRecordedForTheShownSessionOnly() throws {
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh)
        let old = try #require(provider.sessions.first)
        old.simulateExit(.exited(3))
        #expect(surface.exitStatus == .exited(3))

        surface.restart(in: SurfaceFakeHost.zsh)
        #expect(surface.exitStatus == nil)
        old.simulateExit(.signaled(15))
        #expect(surface.exitStatus == nil)
    }

    @Test func restartEndsTheShellAndStartsAPlainOneInTheSameFolder() throws {
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh, launch: TerminalSurfaceLaunch(startupCommand: "claude"))
        let old = try #require(provider.sessions.first)

        surface.restart(in: SurfaceFakeHost.zsh)

        #expect(old.terminateCount == 1)
        let new = try #require(provider.sessions.last)
        #expect(new !== old)
        #expect(new.startCount == 1)
        #expect(surface.session === new)
        #expect(new.configuration?.startupCommand == nil)
        #expect(new.configuration?.workingDirectory == folder)
    }

    @Test func restartWithoutAnEnvironmentAsksTheHost() async throws {
        let surface = makeSurface()
        surface.start(in: SurfaceFakeHost.zsh)
        let old = try #require(provider.sessions.first)
        surface.restart()
        #expect(old.terminateCount == 1)
        #expect(await waitUntil { provider.sessions.count == 2 })
        #expect(surface.session === provider.sessions.last)
    }

    @Test func terminateEndsTheShell() throws {
        let surface = makeSurface()
        surface.terminate() // Nothing to end yet.
        surface.start(in: SurfaceFakeHost.zsh)
        let session = try #require(provider.sessions.first)
        surface.terminate()
        #expect(session.terminateCount == 1)
    }

    @Test func applyAppearanceSendsOnlyWhatChanged() throws {
        let surface = makeSurface()
        surface.apply(TerminalAppearance(fontName: "Monaco", fontSize: 14)) // No session: nothing to do.
        surface.start(in: SurfaceFakeHost.zsh)
        let session = try #require(provider.sessions.first)

        surface.apply(host.appearance)
        #expect(session.appliedFonts.isEmpty)
        #expect(session.appliedCursors.isEmpty)
        #expect(session.appliedThemes.isEmpty)

        let cursor = TerminalCursorSetting(shape: .bar, blinks: false)
        surface.apply(TerminalAppearance(fontName: "Monaco", fontSize: 14, theme: Self.theme, cursor: cursor))
        #expect(session.appliedFonts == ["Monaco 14.0"])
        #expect(session.appliedCursors == [cursor])
        #expect(session.appliedThemes == [Self.theme])

        surface.apply(TerminalAppearance(fontName: "Monaco", fontSize: 14, theme: nil, cursor: cursor))
        #expect(session.appliedFonts.count == 1)
        #expect(session.appliedThemes.count == 1, "a nil theme keeps the session's colors")
    }

    @Test func performForwardsToTheSession() throws {
        let surface = makeSurface()
        #expect(!surface.perform(.clear), "no session")
        surface.start(in: SurfaceFakeHost.zsh)
        let session = try #require(provider.sessions.first)

        #expect(surface.perform(.clear))
        #expect(surface.perform(.jumpToPrompt(.previous)))
        #expect(surface.perform(.copyClean))
        #expect(!surface.perform(.selectLastCommandOutput))
        #expect(surface.perform(.moveViewport(.pageUp)))
        #expect(!surface.perform(.showFind), "a plain view has no find bar")
        #expect(session.actions == ["clear", "jump previous", "copyClean", "selectLastOutput", "move pageUp"])
    }

    private static let theme: TerminalTheme = {
        let color = TerminalColor(rgb: 0x123456)
        let palette = TerminalANSIPalette(
            black: color, red: color, green: color, yellow: color, blue: color, magenta: color, cyan: color,
            white: color, brightBlack: color, brightRed: color, brightGreen: color, brightYellow: color,
            brightBlue: color, brightMagenta: color, brightCyan: color, brightWhite: color
        )
        return TerminalTheme(foreground: color, background: color, cursor: color, selection: color, ansi: palette)
    }()
}
