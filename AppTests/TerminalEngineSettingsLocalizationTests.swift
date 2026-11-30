import Foundation
@testable import Kite
import Testing

/// The Kite terminal section's strings in the `Settings` table: every key has an English and a Vietnamese value, the
/// Vietnamese one is translated, and the line count keeps its argument.
struct TerminalEngineSettingsLocalizationTests {
    /// Every `settings.terminal.engine.*` key (also part of `SettingsLocalizationTests`' full key set).
    static let keys: Set<String> = [
        "settings.terminal.engine", "settings.terminal.engine.kite", "settings.terminal.engine.kite.note",
        "settings.terminal.engine.kiteOnly", "settings.terminal.engine.optionAsMeta",
        "settings.terminal.engine.optionAsMeta.off", "settings.terminal.engine.optionAsMeta.left",
        "settings.terminal.engine.optionAsMeta.right", "settings.terminal.engine.optionAsMeta.both",
        "settings.terminal.engine.scrollback", "settings.terminal.engine.scrollback.hint",
        "settings.terminal.engine.scrollback.value %@",
        "settings.terminal.engine.scrollToBottomOnInput",
    ]

    private func string(_ key: String, language: String) throws -> String {
        let bundle = try LocalizationBundle.bundle(for: language)
        return bundle.localizedString(forKey: key, value: nil, table: "Settings")
    }

    @Test(arguments: ["en", "vi"])
    func everyKeyHasAValue(language: String) throws {
        for key in Self.keys {
            let value = try string(key, language: language)
            #expect(!value.isEmpty, "\(language) \(key)")
            #expect(value != key, "\(language) \(key)")
        }
    }

    @Test func vietnameseIsTranslatedAndKeepsTheArgument() throws {
        for key in Self.keys {
            #expect(try string(key, language: "en") != string(key, language: "vi"), "\(key)")
        }
        let key = "settings.terminal.engine.scrollback.value %@"
        #expect(try String(format: string(key, language: "en"), "10,000") == "10,000 lines")
        #expect(try String(format: string(key, language: "vi"), "10.000") == "10.000 dòng")
    }

    /// G1: the switch is no longer a beta once the Kite engine is the default.
    @Test func engineSwitchReadsAsTheDefaultEngine() throws {
        #expect(try string("settings.terminal.engine.kite", language: "en") == "Kite terminal")
        #expect(try string("settings.terminal.engine.kite", language: "vi") == "Terminal Kite")
        #expect(
            try string("settings.terminal.engine.kite.note", language: "en")
                == "Applies to new terminal tabs. Running tabs keep their engine."
        )
    }

    /// T12w C: the scroll-to-bottom switch in both languages.
    @Test func scrollToBottomSwitchReadsAsInTheBrief() throws {
        let key = "settings.terminal.engine.scrollToBottomOnInput"
        #expect(try string(key, language: "en") == "Scroll to bottom on input")
        #expect(try string(key, language: "vi") == "Cuộn xuống cuối khi gõ")
    }

    /// MAINWAIT: the scrollback length reaches open tabs of both engines too (`followScrollback`).
    @Test func scrollbackHintSaysEveryTab() throws {
        let key = "settings.terminal.engine.scrollback.hint"
        #expect(try string(key, language: "en") == "Applies to every tab, open tabs included.")
        #expect(try string(key, language: "vi") == "Áp dụng cho mọi tab, kể cả tab đang mở.")
    }
}
