import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The real wiring in a hosted window (mirrors `ThemeLiveSwitchTests`): switching the UI text size on the shared
/// settings model re-renders the open window's content at the new scale in place. The terminal panel's header grows
/// and shrinks with the size (so the terminal view's height changes), while the terminal's view stays the same object
/// in the same container and the session is not recreated.
@MainActor
struct TextSizeLiveSwitchTests {
    private static let size = NSSize(width: 600, height: 300)

    @Test func switchingTheTextSizeRescalesWithoutRecreatingTheTerminalView() async throws {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        #expect(settings.uiTextSize == .medium)
        let viewModel = await fixture.makeActivatedViewModel(appearance: settings)
        let probe = ScaleProbe()
        let window = HostingWindowFactory.makeWindow(
            with: VStack(spacing: 0) {
                ScaleProbeView(probe: probe)
                TerminalPanelView(viewModel: viewModel)
            }
            .appTheme(settings),
            size: Self.size,
            appearance: .aqua
        )
        defer { window.close() }
        #expect(await Poll.until { probe.scale == .medium })
        let terminalView = try #require(viewModel.selectedTab?.hostedView)
        let container = try #require(terminalView.superview)
        #expect(await Poll.until { Self.height(of: terminalView) > 0 })
        let mediumHeight = Self.height(of: terminalView)

        settings.uiTextSize = .extraLarge
        #expect(await Poll.until { probe.scale == UITextSize.extraLarge.scale })
        #expect(await Poll.until { Self.height(of: terminalView) < mediumHeight }, "the header grew")

        settings.uiTextSize = .small
        #expect(await Poll.until { probe.scale == UITextSize.small.scale })
        #expect(await Poll.until { Self.height(of: terminalView) > mediumHeight }, "the header shrank")

        settings.uiTextSize = .medium
        #expect(await Poll.until { Self.height(of: terminalView) == mediumHeight }, "back to today's layout")
        #expect(viewModel.selectedTab?.hostedView === terminalView)
        #expect(terminalView.superview === container)
        #expect(terminalView.window === window)
        #expect(fixture.sessionProvider.sessions.count == 1)
    }

    /// The terminal view's height in the window, after a layout pass.
    private static func height(of view: NSView) -> CGFloat {
        view.window?.layoutIfNeeded()
        return view.convert(view.bounds, to: nil).height
    }
}

/// What `ScaleProbeView` last read from its environment.
@MainActor
private final class ScaleProbe {
    var scale: UIScale?
}

private struct ScaleProbeView: View {
    let probe: ScaleProbe
    @Environment(\.uiScale) private var scale

    var body: some View {
        probe.scale = scale
        return Color.clear.frame(height: 0)
    }
}
