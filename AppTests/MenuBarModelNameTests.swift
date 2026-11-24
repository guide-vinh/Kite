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

    /// G3-B: Codex's OpenAI ids read as product names; a snapshot date is left out.
    @Test(arguments: [
        ("gpt-5-codex", "GPT-5 Codex"),
        ("gpt-5", "GPT-5"),
        ("gpt-5.1-codex-mini", "GPT-5.1 Codex Mini"),
        ("gpt-4o-2024-08-06", "GPT-4o"),
        ("GPT-5-Codex", "GPT-5 Codex"),
    ])
    func gptIDsGetTheirShortName(id: String, short: String) {
        #expect(MenuBarModelName.short(id) == short)
    }

    @Test func anUnknownIDIsShownAsItIsAndShortened() {
        #expect(MenuBarModelName.short("o3-mini") == "o3-mini", "not a GPT id: as it is")
        #expect(MenuBarModelName.short("gpt-latest") == "gpt-latest", "no version: as it is")
        #expect(MenuBarModelName.short("claude-mystery") == "claude-mystery", "no family: as it is")
        let long = "an-extremely-long-model-identifier"
        let short = MenuBarModelName.short(long)
        #expect(short.count == Limits.menuBarModelNameLength)
        #expect(short.hasSuffix("…"))
        #expect(long.hasPrefix(String(short.dropLast())))
    }
}
