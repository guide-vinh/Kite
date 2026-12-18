import CoreKit
import EditorKit
import Foundation
@testable import Kite
import os
import Testing

/// AUDIT3 ST16: Settings > Editor has a Tab width stepper over `editor.tabWidth`: it starts from the store, keeps
/// within `Limits.editorTabWidthRange`, writes its key, is a Search Everywhere target, and open editors follow it.
@MainActor
struct EditorTabWidthSettingTests {
    @Test func startsFromTheStoreAndClamps() {
        let store = FakeSettingsStore()
        #expect(EditorSettingsViewModel(store: store).tabWidth == Layout.editorDefaultTabWidth)
        store.set(Limits.editorTabWidthRange.upperBound + 5, for: AppSettings.editorTabWidth)
        #expect(EditorSettingsViewModel(store: store).tabWidth == Limits.editorTabWidthRange.upperBound)
        store.set(0, for: AppSettings.editorTabWidth)
        #expect(EditorSettingsViewModel(store: store).tabWidth == Limits.editorTabWidthRange.lowerBound)
    }

    @Test func aChangeIsStoredClamped() {
        let store = FakeSettingsStore()
        let editor = EditorSettingsViewModel(store: store)
        editor.tabWidth = 2
        #expect(store.value(for: AppSettings.editorTabWidth) == 2)
        editor.tabWidth = Limits.editorTabWidthRange.upperBound + 1
        #expect(editor.tabWidth == Limits.editorTabWidthRange.upperBound)
        #expect(store.value(for: AppSettings.editorTabWidth) == Limits.editorTabWidthRange.upperBound)
    }

    @Test func theStepperIsAnEditorTabTarget() {
        #expect(SettingsControl.editorTabWidth.tab == .editor)
    }

    /// An open editor's configuration reads the shared value, and a view building it is told of a change.
    @Test func openEditorsFollowTheTabWidth() async throws {
        let settings = AppearanceSettingsViewModel(
            store: FakeSettingsStore(),
            appearanceApplier: FakeAppearanceApplier()
        )
        let fixture = EditorFixture(appearance: settings)
        let document = try await fixture.openFile()
        let palette = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .light)
        #expect(fixture.editor.configuration(for: document, palette: palette).tabWidth == Layout.editorDefaultTabWidth)
        let changes = OSAllocatedUnfairLock(initialState: 0)
        withObservationTracking {
            _ = fixture.editor.configuration(for: document, palette: palette)
        } onChange: {
            changes.withLock { $0 += 1 }
        }
        settings.editor.tabWidth = 2
        #expect(changes.withLock { $0 } == 1)
        #expect(fixture.editor.configuration(for: document, palette: palette).tabWidth == 2)
    }
}
