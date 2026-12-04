import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Chat composer (CHATSEND) under the invented conversation of `ChatSnapshotTests`: empty with its placeholder,
/// with three lines of text, while Claude works (Stop and "Sending…"), with the "waiting for a choice" notice and with
/// an error, and with two images waiting (CHATIMAGE: a pasted picture and a file without a thumbnail). A layout
/// check at the narrowest pane width always runs; the PNGs are opt-in (`KITE_SNAPSHOT_DIR`, the
/// render matrix's variants of language and appearance; audit mode: the worst only):
/// `chat-composer-<scene>-<wide|narrow>-<language>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ChatComposerSnapshotTests {
    enum Scene: String, CaseIterable, Sendable {
        case empty, text, working, waiting, error, images
    }

    private static let languages = ["en", "vi"]
    private static let wide = NSSize(width: 560, height: 520)
    private static let narrow = NSSize(width: Layout.chatPaneMinWidth.base, height: 520)

    /// At the narrowest pane, the composer fits its width with every part shown, in both languages.
    @Test(arguments: Scene.allCases)
    func fitsTheNarrowestPane(_ scene: Scene) async throws {
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        for language in Self.languages {
            let (sample, composer) = try await prepare(scene, project: project)
            let view = ChatComposerView(composer: composer, chat: sample.chat, showTerminal: {})
                .environment(\.palette, Palette(theme: .kiteSky))
                .environment(\.locale, Locale(identifier: language))
            let size = NSHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: Self.narrow.width, height: .infinity))
            #expect(size.width <= Self.narrow.width, "\(scene) \(language): \(size.width)")
            #expect(size.height < Self.narrow.height / 2, "\(scene) \(language): \(size.height)")
            sample.chat.close()
            composer.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Scene.allCases)
    func composer(_ scene: Scene) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = try ChatSnapshotSample.makeProject()
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        let matrix = RenderMatrix(suite: Self.self)
        for (width, size) in [("wide", Self.wide), ("narrow", Self.narrow)] {
            for language in matrix.languages(Self.languages) {
                let narrowed = matrix.with(language: language, in: Self.languages)
                for (name, appearance) in narrowed.appearances() {
                    let (sample, composer) = try await prepare(scene, project: project)
                    let view = ChatView(
                        chat: sample.chat, codeFont: Font(NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)),
                        composer: composer
                    )
                    .environment(\.palette, Palette(theme: .kiteSky))
                    .environment(\.locale, Locale(identifier: language))
                    let window = SnapshotRenderer.window(with: view, appearance: appearance, size: size)
                    await sample.settle(in: window)
                    try await Task.sleep(for: SnapshotRenderer.settleTime)
                    let file = "chat-composer-\(scene.rawValue)-\(width)-\(language)"
                    try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
                    window.close()
                    sample.chat.close()
                    composer.close()
                }
            }
        }
    }

    /// The conversation with the scene's session status, and a composer whose session takes text (or, for `.error`,
    /// does not) and never finishes its pause before Return (so a send stays "Sending…").
    private func prepare(
        _ scene: Scene, project: URL
    ) async throws -> (ChatSnapshotSample, ChatComposerViewModel) {
        let sample = try await ChatSnapshotSample(scene: .conversation, project: project)
        let typed = scene != .error
        let composer = ChatComposerViewModel(actions: .init(
            insert: { _ in typed ? .pasted : .claudeNotRunning }, press: { _ in typed },
            sleep: { _ in try await Task.sleep(for: .seconds(3600)) },
            saveImage: { _, _ in URL(filePath: "/tmp/unused.png") }
        ))
        switch scene {
        case .empty:
            sample.chat.refresh(facts: AgentSessionFacts(status: .idle))
        case .text:
            sample.chat.refresh(facts: AgentSessionFacts(status: .idle))
            composer.draft = "Clip the gauge's needle to its arc.\nKeep the label centred.\nThen run the tests."
        case .working:
            sample.chat.refresh(facts: AgentSessionFacts(status: .working, currentTool: "Bash"))
            composer.draft = "Also update the snapshot."
            composer.send(activity: .working, lastPromptID: sample.chat.lastUserPromptID)
        case .waiting:
            sample.chat.refresh(facts: AgentSessionFacts(status: .waiting(.permission)))
        case .error:
            sample.chat.refresh(facts: AgentSessionFacts(status: .idle))
            composer.draft = "Run the tests"
            await composer.send(activity: .idle, lastPromptID: nil)?.value
        case .images:
            sample.chat.refresh(facts: AgentSessionFacts(status: .idle))
            composer.draft = "Why is the gauge clipped here?"
            _ = composer.take(.images([
                ChatImageAttachment(source: .pasted(Data([0]), .png), thumbnail: Self.sampleThumbnail()),
                ChatImageAttachment(source: .file(URL(filePath: "/Users/sample/gauge.webp")), thumbnail: nil),
            ]))
        }
        return (sample, composer)
    }

    /// An invented picture: a diagonal two-colour gradient.
    private static func sampleThumbnail() -> CGImage? {
        let side = 64
        guard let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [
                CGColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1), CGColor(red: 0.9, green: 0.6, blue: 0.2, alpha: 1),
            ] as CFArray,
            locations: nil
        ) else { return nil }
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: side, y: side), options: [])
        return context.makeImage()
    }
}
