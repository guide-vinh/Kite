import AppKit
import CoreKit
import FileSystemKit
@testable import Kite
import os
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`) and layout audit of the Chat view (CHATVIEW, design §2, §5), hosted
/// standalone with a fake reader feeding invented items (`ChatSnapshotSample`): a conversation with tool calls and
/// images, expanded tool calls (Edit diff, input, result, "Show All"), thinking, compaction and notes, the "New
/// messages" pill, and the empty and error states. Files: `chat-<scene>-<size>-<language>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ChatSnapshotTests {
    enum Scene: String, CaseIterable, Sendable {
        case conversation, expanded, notes, pill
        case notFound = "not-found", notAgent = "not-agent", missing, failed, removed, empty
    }

    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let languages = ["en", "vi"]
    private static let windowSize = NSSize(width: 560, height: 760)

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Scene.allCases)
    func chat(_ scene: Scene) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        let matrix = RenderMatrix(suite: Self.self)
        for (size, language) in matrix.pairs(Self.sizes, Self.languages) {
            let narrowed = matrix.with(size: size, in: Self.sizes, language: language, in: Self.languages)
            for (name, appearance) in narrowed.appearances() {
                let sample = try await ChatSnapshotSample(scene: scene, project: project)
                let view = ChatView(
                    chat: sample.chat, codeFont: Font(NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)),
                    chooseFolder: {}, showTerminal: {}
                )
                .environment(\.palette, Palette(theme: .kiteSky))
                .environment(\.uiScale, size.scale)
                .environment(\.locale, Locale(identifier: language))
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.windowSize)
                await sample.settle(in: window)
                let file = "chat-\(scene.rawValue)-\(size.rawValue)-\(language)"
                try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
                window.close()
                sample.chat.close()
            }
        }
    }
}
