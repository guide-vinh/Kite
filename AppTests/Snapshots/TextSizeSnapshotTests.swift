import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 28 round C: each surface at the four UI text sizes, Kite Sky,
/// light and dark, as `ts-<surface>-<size>-<light|dark>.png`, plus one comparison sheet per surface
/// (`ts-sheet-<surface>.png`: the four sizes side by side, light above dark). The size reaches the views the way the
/// app
/// sets it: `.appTheme(_:)` over a settings model whose store holds the size. English. Fakes, except Search
/// Everywhere and Find in Files, which search a real temporary project (as their own snapshot suites do).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TextSizeSnapshotTests {
    enum Surface: String, CaseIterable, Sendable {
        /// The project window with the rail collapsed, two editor tabs and two terminal tabs.
        case window
        case railExpanded = "rail-expanded"
        case searchEverywhere = "search-everywhere"
        case findInFiles = "find-in-files"
        case settings = "settings-appearance"
        case settingsTerminal = "settings-terminal"
        case settingsKeymap = "settings-keymap"
        case welcome
    }

    /// Each capture's pixel size on the sheet (a 2× capture at 0.3 is 0.6 × its size in points).
    private static let sheetScale: CGFloat = 0.3
    /// The Find in Files popup's typical window (as `FindInFilesPopupSnapshotTests`).
    static let findWindowSize = NSSize(width: 1400, height: 900)

    /// What one capture shows: the text size, the appearance and the snapshot name it is audited as.
    typealias Target = (size: UITextSize, appearance: NSAppearance.Name, snapshot: String)

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Surface.allCases)
    func surfaceAtEveryTextSize(_ surface: Surface) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        var cells: [SnapshotSheet.Cell] = []
        // Always full (`RenderMatrix.alwaysFullSuites`): the sheet compares the four sizes side by side.
        let matrix = RenderMatrix(suite: Self.self)
        for (appearanceName, appearance) in matrix.appearances() {
            for size in matrix.with(appearance: appearance).sizes(UITextSize.allCases) {
                let name = "ts-\(surface.rawValue)-\(size.rawValue)-\(appearanceName)"
                let image = try #require(try await capture(surface, size: size, appearance: appearance, snapshot: name))
                try SnapshotRenderer.write(image, to: directory.appending(path: "\(name).png"))
                cells.append(SnapshotSheet.Cell(image: image, caption: "\(size.rawValue) · \(appearanceName)"))
            }
        }
        let sheet = SnapshotSheet(columns: UITextSize.allCases.count, scale: Self.sheetScale, appearance: .aqua)
        let image = try #require(sheet.compose(Self.padded(cells)))
        try SnapshotRenderer.write(image, to: directory.appending(path: "ts-sheet-\(surface.rawValue).png"))
    }

    /// `surface` at `size` in `appearance`, captured and audited as `snapshot`.
    private func capture(
        _ surface: Surface,
        size: UITextSize,
        appearance: NSAppearance.Name,
        snapshot: String
    ) async throws -> NSBitmapImageRep? {
        let target = (size, appearance, snapshot)
        return switch surface {
        case .window: try await projectWindow(target, railExpanded: false)
        case .railExpanded: try await projectWindow(target, railExpanded: true)
        case .searchEverywhere: try await searchEverywhere(target)
        case .findInFiles: try await findInFiles(target)
        case .settings: try await settings(.appearance, target)
        case .settingsTerminal: try await settings(.terminal, target)
        case .settingsKeymap: try await settings(.keymap, target)
        case .welcome: try await welcome(target)
        }
    }

    /// The shared settings model of one render: Kite Sky at `size`, over `store`.
    static func theme(
        _ size: UITextSize,
        store: FakeSettingsStore = FakeSettingsStore()
    ) -> AppearanceSettingsViewModel {
        store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        store.set(size, for: AppSettings.uiTextSize)
        return AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
    }

    private func projectWindow(_ target: Target, railExpanded: Bool) async throws -> NSBitmapImageRep? {
        let (size, appearance, snapshot) = target
        let project = SnapshotProject(
            gitResult: .success(ProjectRailFixture.currentStatus),
            sessions: SnapshotSessions.threeTabs()
        )
        project.fixture.store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        let workspace = try #require(await project.open())
        let railSettings = FakeSettingsStore()
        railSettings.set(railExpanded, for: AppSettings.projectRailIsExpanded)
        let rail = ProjectRailFixture(settings: railSettings)
        await rail.pollOnce()
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .appTheme(Self.theme(size))
        let window = SnapshotRenderer.window(with: content, appearance: appearance)
        await project.expandPackages(in: workspace)
        await SnapshotSessions.openTabs(2, in: workspace.terminal)
        await Self.openFiles(in: project, workspace: workspace)
        let image = try await SnapshotRenderer.capture(window, snapshot: snapshot)
        rail.stop()
        await project.close()
        window.close()
        return image
    }

    /// Two editor tabs (project.yml active with its YAML, the long-named Swift file beside it), so the tab band shows
    /// its chips and the active tab shows its own file's text.
    private static func openFiles(in project: SnapshotProject, workspace: WorkspaceViewModel) async {
        project.fixture.textFiles.setText(
            EditorSnapshotSample.swiftSource, at: SnapshotProject.longFile,
            fingerprint: FakeTextFileService.fingerprint(0)
        )
        project.showsProjectYAML()
        for file in [SnapshotProject.longFile, SnapshotProject.selectedFile] {
            await workspace.editorTabs.open(file, mode: .permanent)
        }
    }

    private func settings(_ tab: SettingsTab, _ target: Target) async throws -> NSBitmapImageRep? {
        let (size, appearance, snapshot) = target
        let store = FakeSettingsStore()
        let settings = Self.theme(size, store: store)
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
            keymap: KeymapSettingsViewModel(store: store),
            navigation: SettingsNavigationViewModel(selectedTab: tab)
        )
        .appTheme(settings)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(TerminalBehaviorSettingsViewModel(store: store))
        .environment(\.locale, Locale(identifier: "en"))
        let scale = size.scale
        let contentSize = NSSize(
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
        )
        let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
        defer { window.close() }
        return try await SnapshotRenderer.capture(window, snapshot: snapshot)
    }

    /// Every cell drawn on a transparent canvas of the largest cell's size (top-left aligned), so the sheet keeps each
    /// capture's proportions (Settings and Welcome grow with the size).
    private static func padded(_ cells: [SnapshotSheet.Cell]) -> [SnapshotSheet.Cell] {
        let width = cells.map(\.image.pixelsWide).max() ?? 0
        let height = cells.map(\.image.pixelsHigh).max() ?? 0
        return cells.map { cell in
            guard cell.image.pixelsWide != width || cell.image.pixelsHigh != height,
                  let canvas = NSBitmapImageRep(
                      bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                      bytesPerRow: 0, bitsPerPixel: 0
                  ),
                  let context = NSGraphicsContext(bitmapImageRep: canvas)
            else {
                return cell
            }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            let imageHeight = CGFloat(cell.image.pixelsHigh)
            cell.image.draw(in: NSRect(
                x: 0, y: CGFloat(height) - imageHeight, width: CGFloat(cell.image.pixelsWide), height: imageHeight
            ))
            NSGraphicsContext.restoreGraphicsState()
            return SnapshotSheet.Cell(image: canvas, caption: cell.caption)
        }
    }
}
