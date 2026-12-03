import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Editor tab chips and terminal pills, hosted: a chip is content-sized between 155 and 220 pt (Floating Glass spec
/// §2), and the selected chip / pill is drawn raised (`ChipFill`) while the others show the surface under them.
@MainActor
struct TabChipTests {
    /// Tall enough that the probed row sits well below the hosting window's title bar and toolbar.
    private static let size = NSSize(width: 600, height: 200)
    /// The height of the probed strip at the bottom of the window.
    private static let stripHeight: CGFloat = 60
    /// A point inside a chip's leading padding (clear of its 1 pt edge and its glyph), at the strip's middle.
    private static let insidePadding = CGPoint(x: 4, y: size.height - stripHeight / 2)
    /// The file name the minimum width is measured against (Floating Glass spec §2).
    private static let wholeName = "Sample1.swift"
    /// A maximum no chip reaches, so the chip reports its own fit.
    private static let unconstrained: CGFloat = 2000

    private func makeTabs(_ names: [String]) async -> EditorTabsFixture {
        let fixture = EditorTabsFixture()
        for name in names where !EditorTabsFixture.names.contains(name) {
            fixture.service.setText(
                "x\n",
                at: EditorTabsFixture.file(name),
                fingerprint: FakeTextFileService.fingerprint(9)
            )
        }
        for name in names {
            await fixture.tabs.open(EditorTabsFixture.file(name), mode: .permanent)
        }
        return fixture
    }

    private func chip(_ tab: EditorTab, active: Bool, namespace: Namespace.ID) -> EditorTabButton {
        EditorTabButton(
            tab: tab, isActive: active, help: "", chipNamespace: namespace,
            menu: EditorTabContextMenu(
                tabID: tab.id, url: tab.url, isPreview: false, index: 0, count: 1,
                projectRoot: EditorTabsFixture.project
            ),
            onSelect: {}, onKeepOpen: {}, onClose: {}, perform: { _ in }
        )
    }

    private func width(
        of name: String,
        active: Bool = true,
        minimum: CGFloat = Layout.editorTabMinWidth.base,
        maximum: CGFloat = Layout.editorTabMaxWidth.base
    ) async throws -> CGFloat {
        let fixture = await makeTabs([name])
        let tab = try #require(fixture.tabs.tabs.first)
        let view = ChipWidthProbe { namespace in
            chip(tab, active: active, namespace: namespace)
                .chipWidth(minimum: minimum, maximum: maximum)
        }
        return NSHostingView(rootView: view.environment(\.palette, Palette(theme: .kiteSky))).fittingSize.width
    }

    /// `colour` as the same hosted-window capture draws it (colour management moves a SwiftUI fill slightly off its
    /// asset value, so pixels are compared with a reference fill drawn the same way).
    private func reference(_ colour: Color, _ appearance: NSAppearance.Name) async throws -> RGBA {
        let window = HostingWindowFactory.makeWindow(with: colour, size: Self.size, appearance: appearance)
        defer { window.close() }
        let point = CGPoint(x: Self.size.width / 2, y: Self.insidePadding.y)
        _ = await Poll.until { PixelProbe.color(in: window, at: point) != nil }
        return try #require(PixelProbe.color(in: window, at: point))
    }

    @Test func theTokensAre155And220() {
        #expect(Layout.editorTabMinWidth.base == 155)
        #expect(Layout.editorTabMaxWidth.base == 220)
    }

    /// The minimum exists so that two tabs stay distinguishable: the chip's own fit for this name, selected (medium
    /// weight, the widest) and not, is inside it, so the strip's minimum width never cuts the name at Medium.
    @Test(arguments: [true, false])
    func theMinimumShowsTheNameWhole(active: Bool) async throws {
        let fit = try await width(of: Self.wholeName, active: active, minimum: 1, maximum: Self.unconstrained)
        #expect(fit <= Layout.editorTabMinWidth.base)
    }

    @Test func aShortNameGetsTheMinimumWidth() async throws {
        #expect(try await width(of: "a.c") == Layout.editorTabMinWidth.base)
    }

    @Test func aLongNameStopsAtTheMaximumWidth() async throws {
        let name = "AVeryLongFileNameThatWouldNeverFitInsideOneEditorTabChip.swift"
        #expect(try await width(of: name) == Layout.editorTabMaxWidth.base)
    }

    @Test func aMiddleNameIsContentSized() async throws {
        let width = try await width(of: "StatusParser.swift")
        #expect(width > Layout.editorTabMinWidth.base)
        #expect(width < Layout.editorTabMaxWidth.base)
    }

    /// When the band must shrink its chips, the lowered maximum wins (never below the minimum).
    @Test func aShrunkMaximumIsHonoured() async throws {
        let name = "AVeryLongFileNameThatWouldNeverFitInsideOneEditorTabChip.swift"
        #expect(try await width(of: name, maximum: 180) == 180)
        #expect(try await width(of: name, maximum: 40) == Layout.editorTabMinWidth.base)
    }

    @Test(.tags(.rendering), .runsRendering, arguments: [NSAppearance.Name.aqua, .darkAqua])
    func onlyTheActiveEditorChipIsRaised(appearance: NSAppearance.Name) async throws {
        let fixture = await makeTabs(["a.swift", "b.swift"])
        let tabs = fixture.tabs.tabs
        let palette = Palette(theme: .kiteSky)
        let strip = ChipWidthProbe { namespace in
            HStack(spacing: 0) {
                chip(tabs[0], active: true, namespace: namespace).frame(width: 150)
                chip(tabs[1], active: false, namespace: namespace).frame(width: 150)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.stripHeight)
        .background(palette.tabStripBackground)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .environment(\.palette, palette)
        let window = HostingWindowFactory.makeWindow(with: strip, size: Self.size, appearance: appearance)
        defer { window.close() }
        let chipFill = try await reference(palette.chipFill, appearance)
        let band = try await reference(palette.tabStripBackground, appearance)
        let first = PixelProbe.color(in: window, at: Self.insidePadding)
        #expect(PixelProbe.matches(first, chipFill), "\(String(describing: first)) vs chip \(chipFill)")
        let second = PixelProbe.color(in: window, at: CGPoint(x: 150 + Self.insidePadding.x, y: Self.insidePadding.y))
        #expect(PixelProbe.matches(second, band), "\(String(describing: second)) vs band \(band)")
    }

    @Test(.tags(.rendering), .runsRendering, arguments: [NSAppearance.Name.aqua, .darkAqua])
    func onlyTheSelectedPillIsRaised(appearance: NSAppearance.Name) async throws {
        let terminal = TerminalTestFixture()
        terminal.sessionProvider.queued = [FakeTerminalSession(title: "zsh"), FakeTerminalSession(title: "claude")]
        await terminal.loader.load()
        let viewModel = terminal.makeViewModel()
        await viewModel.activate()
        await SnapshotSessions.openTabs(2, in: viewModel)
        let tabs = viewModel.tabs
        try #require(tabs.count == 2)
        let palette = Palette(theme: .kiteSky)
        let header = ChipWidthProbe { namespace in
            HStack(spacing: 0) {
                TerminalTabButton(tab: tabs[0], isSelected: false, chipNamespace: namespace, onSelect: {}, onClose: {})
                    .frame(width: 150)
                TerminalTabButton(tab: tabs[1], isSelected: true, chipNamespace: namespace, onSelect: {}, onClose: {})
                    .frame(width: 150)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.stripHeight)
        .background(palette.terminalBackground)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .environment(\.palette, palette)
        let window = HostingWindowFactory.makeWindow(with: header, size: Self.size, appearance: appearance)
        defer {
            window.close()
            viewModel.terminateAll()
        }
        let chipFill = try await reference(palette.chipFill, appearance)
        let surface = try await reference(palette.terminalBackground, appearance)
        let first = PixelProbe.color(in: window, at: Self.insidePadding)
        #expect(PixelProbe.matches(first, surface), "\(String(describing: first)) vs surface \(surface)")
        let second = PixelProbe.color(in: window, at: CGPoint(x: 150 + Self.insidePadding.x, y: Self.insidePadding.y))
        #expect(PixelProbe.matches(second, chipFill), "\(String(describing: second)) vs chip \(chipFill)")
    }
}

/// Gives hosted chips a `Namespace` (they need one for the moving plate).
private struct ChipWidthProbe<Content: View>: View {
    @Namespace private var namespace
    @ViewBuilder let content: (Namespace.ID) -> Content

    var body: some View {
        content(namespace)
    }
}
