import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings → General → Restore terminal output (FR-TERM-25): the typed key and its default, the view model reading
/// and writing it, the footnote's number from `Limits`, and the row's English and Vietnamese text (with N6's "comes
/// back
/// once" sentence).
@MainActor
struct RestoreTerminalOutputSettingsTests {
    private let store = FakeSettingsStore()

    @Test func theSwitchReadsAndWritesItsKey() {
        #expect(GeneralSettingsViewModel(store: store).restoresTerminalOutput)
        #expect(!store.hasValue(for: AppSettings.terminalRestoresScrollback))
        GeneralSettingsViewModel(store: store).restoresTerminalOutput = false
        #expect(!store.value(for: AppSettings.terminalRestoresScrollback))
        #expect(!GeneralSettingsViewModel(store: store).restoresTerminalOutput)
        #expect(GeneralSettingsViewModel(store: store).restoresTerminalTabs) // The tabs switch is its own key.
    }

    @Test func theFootnotesNumberIsTheLimitFormattedForTheLocale() {
        let viewModel = GeneralSettingsViewModel(store: store)
        #expect(viewModel.restoredOutputLineCount(locale: Locale(identifier: "en_US")) == "2,000")
        #expect(viewModel.restoredOutputLineCount(locale: Locale(identifier: "vi_VN")) == "2.000")
    }

    /// The note also says (fix round 2, N6; decision 7.2) that turning the switch off deletes nothing: output saved
    /// before still comes back once, at the next restore.
    @Test(arguments: [
        (
            "en",
            "Restore terminal output",
            "Keeps up to 2,000 lines per tab on this Mac. Turned off, it saves nothing more, but output saved before "
                + "comes back once, at the next restore."
        ),
        (
            "vi",
            "Khôi phục nội dung terminal",
            "Lưu tối đa 2.000 dòng cho mỗi tab trên máy Mac này. Khi tắt, Kite không lưu thêm, nhưng nội dung đã lưu "
                + "trước đó vẫn hiện lại một lần ở lần khôi phục kế tiếp."
        ),
    ])
    func theRowsTextInBothLanguages(language: String, title: String, note: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let text = { (key: String) in bundle.localizedString(forKey: key, value: nil, table: "Settings") }
        #expect(text("settings.general.restoresTerminalOutput") == title)
        let count = GeneralSettingsViewModel(store: store)
            .restoredOutputLineCount(locale: Locale(identifier: language == "vi" ? "vi_VN" : "en_US"))
        #expect(String(format: text("settings.general.restoresTerminalOutput.note %@"), count) == note)
    }
}
