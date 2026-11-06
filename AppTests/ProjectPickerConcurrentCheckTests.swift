import Foundation
@testable import Kite
import Testing

/// `ProjectPickerViewModel.refreshAvailability()` checks all folders at once and applies each result as it lands: a
/// path
/// that never returns (an unmounted drive) delays no other row. Shared with Welcome, whose list order and "the list
/// changed while checking" guard stay.
@MainActor
struct ProjectPickerConcurrentCheckTests {
    private static let slow = URL(filePath: "/Volumes/Gone/slow", directoryHint: .isDirectory)
    private static let present = URL(filePath: "/Developer/present", directoryHint: .isDirectory)
    private static let missing = URL(filePath: "/Developer/missing", directoryHint: .isDirectory)

    private func makePicker(_ validator: GatedFolderValidator) -> ProjectPickerViewModel {
        let store = FakeSettingsStore()
        store.set([Self.slow, Self.present, Self.missing], for: AppSettings.recentProjects)
        return ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: validator, appName: "Kite",
            logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
    }

    private func availability(_ picker: ProjectPickerViewModel) -> [Bool] {
        picker.recentItems.map(\.isAvailable)
    }

    @Test func aSlowPathDelaysNoOtherRowAndTheOrderStays() async {
        let validator = GatedFolderValidator(directories: [Self.present], slowPath: Self.slow)
        let picker = makePicker(validator)
        let check = Task { await picker.refreshAvailability() }
        #expect(await Poll.until { picker.recentItems.last?.isAvailable == false }, "marked behind the slow path")
        #expect(availability(picker) == [true, true, false], "the slow row keeps its last known state")
        #expect(picker.recentItems.map(\.url) == [Self.slow, Self.present, Self.missing])
        validator.release()
        await check.value
        #expect(availability(picker) == [false, true, false])
        #expect(picker.recentItems.map(\.url) == [Self.slow, Self.present, Self.missing])
    }

    @Test func aListChangedWhileCheckingDropsTheLateResults() async {
        let validator = GatedFolderValidator(directories: [Self.present], slowPath: Self.slow)
        let picker = makePicker(validator)
        let check = Task { await picker.refreshAvailability() }
        #expect(await Poll.until { picker.recentItems.last?.isAvailable == false })
        picker.removeRecent(Self.present)
        validator.release()
        await check.value
        #expect(picker.recentItems.map(\.url) == [Self.slow, Self.missing])
        #expect(picker.recentItems.first?.isAvailable == true, "a result for the old list is not applied")
    }
}
