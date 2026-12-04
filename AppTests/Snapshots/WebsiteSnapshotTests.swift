import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for the website (brief 41 C), Kite Sky, Medium, English, light and dark:
/// - `hero-window`: the project window (1440 × 900) with a Swift file open, the tree with git letters, and a terminal
///   with ordinary shell work (`WebsiteSnapshotWindow`);
/// - `ai-hero-strip`: one terminal header with three tabs, "+" and the sparkle (window content only, no title bar);
/// - `ai-hero-started`: the terminal panel after New AI Session opened its tab and the invented stand-in tool `aide`
///   printed its banner (window content only). The sparkle on the tab stays unlit: it lights only for `claude`.
/// Fakes only; the terminal text is fed into real Kite terminal views that never start (no shell, no tool runs).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WebsiteSnapshotTests {
    private static let size = UITextSize.medium
    private static let rowGap: CGFloat = 12
    private static let panelSize = NSSize(width: 900, height: 360)
    /// The title bar's hairline drawn over the content's first row; cropped off with it.
    private static let titleBarSeparator: CGFloat = 1

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func heroWindow() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let sessions = output.sessions(titles: WebsiteSnapshotSample.heroTabTitles)
            let window = try #require(await WebsiteSnapshotWindow(appearance: appearance, sessions: sessions))
            await SnapshotSessions.openTabs(sessions.count, in: window.workspace.terminal)
            try await window.openSourceFile()
            #expect(window.workspace.editorTabs.activeEditor?.document?.language == .swift)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(WebsiteSnapshotSample.shellText)
            try await SnapshotRenderer.render(
                window.window, name: "hero-window", appearance: name, in: directory,
                backdrop: Self.backdrop(appearance),
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            await window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func aiStrip() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let fixture = TerminalTestFixture()
            fixture.sessionProvider.queued = WebsiteSnapshotSample.shellTabTitles.map { FakeTerminalSession(title: $0) }
            let terminal = await fixture.makeActivatedViewModel()
            await SnapshotSessions.openTabs(WebsiteSnapshotSample.shellTabTitles.count, in: terminal)
            let strip = TerminalTabBarView(viewModel: terminal)
                .padding(.vertical, Self.rowGap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Palette(theme: .kiteSky).terminalBackground)
                .appTheme(TextSizeSnapshotTests.theme(Self.size))
            let height = Self.size.scale.length(Layout.terminalHeaderHeight) + 2 * Self.rowGap
            let window = SnapshotRenderer.window(
                with: strip, appearance: appearance, size: NSSize(width: Self.panelSize.width, height: height)
            )
            try await Self.renderContent(of: window, name: "ai-hero-strip-\(name)", in: directory)
            terminal.terminateAll()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func aiStarted() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let fixture = TerminalTestFixture()
            fixture.settings.set(WebsiteSnapshotSample.toolCommand, for: AppSettings.aiSessionCommand)
            fixture.sessionProvider.queued = WebsiteSnapshotSample.shellTabTitles.map { FakeTerminalSession(title: $0) }
                + output.sessions(titles: [WebsiteSnapshotSample.toolTabTitle])
            let terminal = await fixture.makeActivatedViewModel()
            await SnapshotSessions.openTabs(WebsiteSnapshotSample.shellTabTitles.count, in: terminal)
            await terminal.startAISession()
            let started = try #require(fixture.session(of: terminal.selectedTab))
            #expect(started.title == WebsiteSnapshotSample.toolTabTitle)
            #expect(started.configuration?.startupCommand == WebsiteSnapshotSample.toolCommand)
            let panel = TerminalPanelView(viewModel: terminal)
                .appTheme(TextSizeSnapshotTests.theme(Self.size))
                .environment(\.locale, Locale(identifier: "en"))
            let window = SnapshotRenderer.window(with: panel, appearance: appearance, size: Self.panelSize)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(WebsiteSnapshotSample.toolStartedText)
            try await Self.renderContent(
                of: window, name: "ai-hero-started-\(name)", in: directory, backdrop: Self.backdrop(appearance),
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            terminal.terminateAll()
            window.close()
        }
    }

    /// Like `SnapshotRenderer.render`, but writes only the window's content (`<name>.png`): the website shows the
    /// panel, not an empty title bar above it.
    private static func renderContent(
        of window: NSWindow, name: String, in directory: URL, backdrop: CGColor? = nil, terminalViews: [NSView] = []
    ) async throws {
        let image = try await SnapshotRenderer.capture(
            window, snapshot: name, backdrop: backdrop, terminalViews: terminalViews
        )
        guard let image, let cgImage = image.cgImage else {
            Issue.record("Nothing captured for \(name)")
            return
        }
        let scale = CGFloat(cgImage.height) / window.frame.height
        let content = window.contentLayoutRect
        let top = window.frame.height - content.maxY + Self.titleBarSeparator
        let crop = CGRect(
            x: content.minX * scale, y: top * scale,
            width: content.width * scale, height: (content.height - Self.titleBarSeparator) * scale
        ).integral
        let cropped = try #require(cgImage.cropping(to: crop))
        try SnapshotRenderer.write(NSBitmapImageRep(cgImage: cropped), to: directory.appending(path: "\(name).png"))
    }

    /// The terminal's background in `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        }
        return color
    }
}
