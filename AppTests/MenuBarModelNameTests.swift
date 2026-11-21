import Foundation
@testable import Kite
import Testing

/// Step 52, pure: a model id's short name (`MenuBarModelName`).
struct MenuBarModelNameTests {
    @Test(arguments: [
        ("claude-opus-5-5", "Opus 5.5"),
        ("claude-sonnet-4-5", "Sonnet 4.5"),
        ("claude-haiku-4-5-20251001", "Haiku 4.5"),
        ("claude-opus-4-1-20250805", "Opus 4.1"),
        ("claude-3-5-sonnet-20241022", "Sonnet 3.5"),
        ("claude-opus-4-6[1m]", "Opus 4.6"),
        ("claude-opus-5", "Opus 5"),
    ])
    func claudeIDsGetTheirShortName(id: String, short: String) {
        #expect(MenuBarModelName.short(id) == short)
    }

    @Test func anUnknownIDIsShownAsItIsAndShortened() {
        #expect(MenuBarModelName.short("gpt-5-codex") == "gpt-5-codex")
        #expect(MenuBarModelName.short("claude-mystery") == "claude-mystery", "no family: as it is")
        let long = "an-extremely-long-model-identifier"
        let short = MenuBarModelName.short(long)
        #expect(short.count == Limits.menuBarModelNameLength)
        #expect(short.hasSuffix("…"))
        #expect(long.hasPrefix(String(short.dropLast())))
    }
}
