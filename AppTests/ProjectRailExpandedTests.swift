import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The rail's expanded state (brief 28b): collapsed by default, persisted app-wide through the settings store, and the
/// rail's column width follows it.
@MainActor
struct ProjectRailExpandedTests {
    private static let kite = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private let settings = FakeSettingsStore()

    private func makeViewModel() -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: FakeProjectRailSource([Self.kite]), switcher: FakeProjectWindowSwitcher(),
            revealer: FakeFileRevealer(), pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(),
            settings: settings, announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailExpandedTests")
        )
    }

    @Test func defaultIsCollapsed() {
        #expect(AppSettings.projectRailIsExpanded.defaultValue == false)
        #expect(AppSettings.projectRailIsExpanded.name == "projectRail.isExpanded")
        let viewModel = makeViewModel()
        #expect(!viewModel.isExpanded)
        #expect(!settings.hasValue(for: AppSettings.projectRailIsExpanded))
    }

    @Test func toggleWritesTheSettingAndANewViewModelReadsIt() {
        let viewModel = makeViewModel()
        viewModel.toggleExpanded()
        #expect(viewModel.isExpanded)
        #expect(settings.value(for: AppSettings.projectRailIsExpanded) == true)
        #expect(makeViewModel().isExpanded)
        viewModel.toggleExpanded()
        #expect(!viewModel.isExpanded)
        #expect(settings.value(for: AppSettings.projectRailIsExpanded) == false)
        #expect(!makeViewModel().isExpanded)
    }

    @Test func settingTheSameStateWritesNothing() {
        let viewModel = makeViewModel()
        viewModel.setExpanded(false)
        #expect(!settings.hasValue(for: AppSettings.projectRailIsExpanded))
    }

    @Test func columnWidthFollowsTheState() {
        let viewModel = makeViewModel()
        // RAILCENTER: collapsed, as wide as the traffic lights need (72 + 12 - 8).
        #expect(viewModel.railWidth(at: .medium) == 76)
        #expect(viewModel.columnWidth(at: .medium) == 76) // No edge: the rail sits on the glass.
        #expect(viewModel.columnWidth(at: .medium) == Double(Layout.projectRailCollapsedMinimumWidth))
        viewModel.setExpanded(true)
        #expect(viewModel.railWidth(at: .medium) == 212)
        #expect(viewModel.columnWidth(at: .medium) == 212)
    }

    /// Fix round 1 (F1): the window minimum grows by what the expanded rail takes beyond the collapsed one (720 + 136),
    /// enough for the rail, the sidebar's minimum and the main area's minimum; collapsing restores it.
    @Test func windowMinimumWidthFollowsTheState() {
        let viewModel = makeViewModel()
        #expect(viewModel.windowMinWidth(at: .medium) == Layout.windowMinWidth.base)
        viewModel.setExpanded(true)
        #expect(viewModel.windowMinWidth(at: .medium) == 856)
        let needed = viewModel.columnWidth(at: .medium) + Layout.sidebarMinWidth + Layout.mainAreaMinWidth
        #expect(Double(viewModel.windowMinWidth(at: .medium)) >= needed)
        viewModel.setExpanded(false)
        #expect(viewModel.windowMinWidth(at: .medium) == Layout.windowMinWidth.base)
    }
}
