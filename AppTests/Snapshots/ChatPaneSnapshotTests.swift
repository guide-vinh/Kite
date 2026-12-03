import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`) and layout audit of each tab's Chat in the terminal panel (CHATVIEW
/// P4, design §9): the real `TerminalPanelView` with fake tabs (their terminals are blank), the tab bar's Chat control
/// and the first tab's Chat fed invented items (`ChatPaneSnapshotSample`). Scenes: beside the terminal (B) and
/// maximized, in place of the terminal (A) with its "Terminal | Chat" control and footer, both closed, the toggle off
/// on
/// a shell tab, B in a window too narrow for both, and B's not-found and file-removed states. Files:
/// `chatpane-<scene>-<size>-<language>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ChatPaneSnapshotTests {
    enum Scene: String, CaseIterable, Sendable {
        case beside, maximized, inPlace = "in-place", closed, closedInPlace = "closed-in-place", disabled, narrow
        case notFound = "not-found", removed

        var layout: ChatLayout {
            [.inPlace, .closedInPlace].contains(self) ? .inPlaceOfTerminal : .besideTerminal
        }

        var windowSize: NSSize {
            self == .narrow ? NSSize(width: 560, height: 620) : NSSize(width: 1100, height: 620)
        }
    }

    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let languages = ["en", "vi"]

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Scene.allCases)
    func pane(_ scene: Scene) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        let matrix = RenderMatrix(suite: Self.self)
        for (size, language) in matrix.pairs(Self.sizes, Self.languages) {
            let narrowed = matrix.with(size: size, in: Self.sizes, language: language, in: Self.languages)
            for (name, appearance) in narrowed.appearances() {
                let sample = try await ChatPaneSnapshotSample(scene: scene, project: project)
                let view = TerminalPanelView(viewModel: sample.terminal, chat: sample.chat)
                    .appTheme(TextSizeSnapshotTests.theme(size))
                    .environment(\.locale, Locale(identifier: language))
                    .environment(\.controlActiveState, .key)
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: scene.windowSize)
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                await sample.settle()
                let file = "chatpane-\(scene.rawValue)-\(size.rawValue)-\(language)"
                try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
                window.close()
                sample.close()
            }
        }
    }
}
