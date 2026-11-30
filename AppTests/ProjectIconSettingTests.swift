import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings > General > Show project icons in the rail: on by default, written to its key, and reaching the app's
/// `ProjectIconStore` at once through the composition root.
@MainActor
struct ProjectIconSettingTests {
    @Test func isOnByDefaultAndWritesItsKey() {
        let store = FakeSettingsStore()
        #expect(AppSettings.projectRailShowsProjectIcons.defaultValue)
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.showsProjectIcons)
        viewModel.showsProjectIcons = false
        #expect(store.value(for: AppSettings.projectRailShowsProjectIcons) == false)
        #expect(!GeneralSettingsViewModel(store: store).showsProjectIcons)
    }

    @Test func theSwitchReachesTheStore() {
        let store = FakeSettingsStore()
        let icons = ProjectIconStore(provider: FakeProjectIconProvider(), isEnabled: true)
        let viewModel = GeneralSettingsViewModel(store: store)
        AppEnvironment.follow(viewModel, with: icons)
        viewModel.showsProjectIcons = false
        #expect(!icons.isEnabled)
        viewModel.showsProjectIcons = true
        #expect(icons.isEnabled)
    }

    @Test func theStoreStartsFromTheSetting() {
        let store = FakeSettingsStore()
        store.set(false, for: AppSettings.projectRailShowsProjectIcons)
        #expect(!AppEnvironment.projectIconStore(store: store).isEnabled)
        #expect(AppEnvironment.projectIconStore(store: FakeSettingsStore()).isEnabled)
    }
}
