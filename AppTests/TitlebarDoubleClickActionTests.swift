@testable import Kite
import Testing

/// Parsing the system's "double-click a window's title bar to" setting (pure; no machine state is read).
struct TitlebarDoubleClickActionTests {
    @Test(arguments: [
        ("Maximize", TitlebarDoubleClickAction.zoom),
        ("Fill", .zoom),
        ("Minimize", .minimize),
        ("None", .none),
    ])
    func actionKeyWins(value: String, expected: TitlebarDoubleClickAction) {
        #expect(TitlebarDoubleClickAction(action: value, legacyMinimize: true) == expected)
        #expect(TitlebarDoubleClickAction(action: value, legacyMinimize: nil) == expected)
    }

    @Test func withoutAnySettingTheWindowZooms() {
        #expect(TitlebarDoubleClickAction(action: nil, legacyMinimize: nil) == .zoom)
        #expect(TitlebarDoubleClickAction(action: "Unknown", legacyMinimize: false) == .zoom)
    }

    @Test func legacyMinimizeKeyAppliesWithoutTheNewKey() {
        #expect(TitlebarDoubleClickAction(action: nil, legacyMinimize: true) == .minimize)
    }
}
