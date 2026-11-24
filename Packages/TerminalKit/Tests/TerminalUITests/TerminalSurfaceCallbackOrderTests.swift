import AppKit
import CoreKit
import Foundation
import TerminalUI
import Testing

/// Pins the order in which `TerminalSurface` wires and starts a new session (its doc comment, steps 1-6): hosts such
/// as Kite chain the session's callbacks in `prepareSession` and rely on the surface's own `onExit` running first.
@MainActor
struct TerminalSurfaceCallbackOrderTests {
    private let provider = SurfaceFakeProvider()
    private let host = SurfaceFakeHost()

    private func makeSurface() -> TerminalSurface {
        TerminalSurface(
            configuration: TerminalEmbedConfiguration(
                loggerSubsystem: "test.surface", workingDirectory: FileManager.default.temporaryDirectory
            ),
            host: host, sessionProvider: provider
        )
    }

    @Test func prepareRunsAfterTheSurfacesExitHandlerAndBeforeTheSessionIsShownOrStarted() throws {
        let surface = makeSurface()
        var events: [String] = []
        surface.prepareSession = { session in
            let fake = session as? SurfaceFakeSession
            events.append("prepare exitSet=\(session.onExit != nil) shown=\(surface.session != nil) "
                + "started=\(fake?.startCount ?? -1)")
        }
        surface.onSessionAttached = { session, environment in
            let fake = session as? SurfaceFakeSession
            events.append("attached shown=\(surface.session === session) started=\(fake?.startCount ?? -1) "
                + "shell=\(environment.shell?.lastPathComponent ?? "-")")
        }
        let session = SurfaceFakeSession()
        session.onStart = { events.append("start shown=\(surface.session === session)") }
        provider.queued = [session]

        surface.start(in: SurfaceFakeHost.zsh)

        #expect(events == [
            "prepare exitSet=true shown=false started=0",
            "attached shown=true started=0 shell=zsh",
            "start shown=true",
        ])
    }

    @Test func aChainedExitHandlerRunsAfterTheSurfacesOwn() throws {
        let surface = makeSurface()
        var events: [String] = []
        surface.prepareSession = { session in
            let previous = session.onExit
            session.onExit = { status in
                previous?(status)
                events.append("host sees exited(2)=\(surface.exitStatus == .exited(2))")
            }
        }
        surface.start(in: SurfaceFakeHost.zsh)
        let session = try #require(provider.sessions.first)

        session.simulateExit(.exited(2))

        #expect(events == ["host sees exited(2)=true"])
    }

    @Test func callbacksChainedInPrepareKeepTheirOrder() throws {
        let surface = makeSurface()
        var events: [String] = []
        surface.prepareSession = { session in
            session.onBell = { events.append("bell 1") }
            let first = session.onBell
            session.onBell = {
                first?()
                events.append("bell 2")
            }
        }
        surface.start(in: SurfaceFakeHost.zsh)
        let session = try #require(provider.sessions.first)

        session.onBell?()

        #expect(events == ["bell 1", "bell 2"])
    }

    @Test func aFailedStartRunsOnFailureAfterTheSessionWasShown() throws {
        let surface = makeSurface()
        var events: [String] = []
        surface.onSessionAttached = { _, _ in events.append("attached") }
        surface.onFailure = { error in
            events.append("failed noUsableShell=\(error == .start(.noUsableShell)) shown=\(surface.session != nil)")
        }
        let session = SurfaceFakeSession()
        session.startError = .noUsableShell
        provider.queued = [session]

        surface.start(in: SurfaceFakeHost.zsh)

        #expect(events == ["attached", "failed noUsableShell=true shown=false"])
    }
}
