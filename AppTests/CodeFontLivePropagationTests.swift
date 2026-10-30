import CoreKit
import EditorKit
import Foundation
@testable import Kite
import os
import Testing

/// View > Bigger / Smaller / Actual Size on the one shared settings model reaches every window at once: the
/// terminal sessions of every panel (`TerminalAppearanceSync`, one per window) and the editors of every window
/// (`EditorViewModel.configuration` reads the shared model, not the store).
@MainActor
struct CodeFontLivePropagationTests {
    /// Two windows' terminal panels over `settings`, each with two open fake sessions.
    private func twoPanels(
        settings: AppearanceSettingsViewModel
    ) -> (syncs: [TerminalAppearanceSync], sessions: [[FakeTerminalSession]]) {
        var syncs: [TerminalAppearanceSync] = []
        var sessions: [[FakeTerminalSession]] = []
        for _ in 0 ..< 2 {
            let panelSessions = [FakeTerminalSession(), FakeTerminalSession()]
            let sync = TerminalAppearanceSync(appearance: settings)
            sync.sessions = { panelSessions }
            sync.startObserving()
            syncs.append(sync)
            sessions.append(panelSessions)
        }
        return (syncs, sessions)
    }

    @Test func biggerReachesEverySessionOfEveryPanel() async {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let panels = twoPanels(settings: settings)
        defer { panels.syncs.forEach { $0.stop() } }
        let all = panels.sessions.flatMap(\.self)
        let bigger = Layout.terminalDefaultFontSize + Limits.codeFontZoomStep

        settings.makeCodeFontBigger()

        #expect(await Poll.until { all.allSatisfy { $0.appliedFonts.last?.size == bigger } })
        #expect(all.allSatisfy { $0.appliedFonts.count == 1 })

        settings.resetCodeFontSize()
        #expect(await Poll.until { all.allSatisfy { $0.appliedFonts.last?.size == Layout.terminalDefaultFontSize } })
    }

    @Test func biggerReachesTheEditorsOfEveryWindow() async throws {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let windows = [EditorFixture(appearance: settings), EditorFixture(appearance: settings)]
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        var documents: [EditorDocument] = []
        for window in windows {
            try await documents.append(window.openFile())
        }
        let sizes = { zip(windows, documents).map { $0.editor.configuration(for: $1, palette: palette).fontSize } }
        #expect(sizes() == [Layout.editorDefaultFontSize, Layout.editorDefaultFontSize])

        settings.makeCodeFontBigger()
        settings.makeCodeFontBigger()

        let bigger = Layout.editorDefaultFontSize + 2 * Limits.codeFontZoomStep
        #expect(sizes() == [bigger, bigger])
        settings.makeCodeFontSmaller()
        #expect(sizes() == [bigger - Limits.codeFontZoomStep, bigger - Limits.codeFontZoomStep])
    }

    /// A view building the editor configuration observes the editor size (so SwiftUI re-renders every editor).
    @Test func editorConfigurationObservesTheEditorSize() async throws {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let fixture = EditorFixture(appearance: settings)
        let document = try await fixture.openFile()
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        let changes = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = fixture.editor.configuration(for: document, palette: palette)
        } onChange: {
            changes.withLock { $0 += 1 }
        }
        settings.makeCodeFontBigger()
        #expect(changes.withLock { $0 } == 1)
    }
}
