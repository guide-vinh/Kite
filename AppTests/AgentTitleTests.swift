import Foundation
@testable import Kite
import Testing

/// Step 52, pure: a leading Claude Code or Codex glyph is split off the title (`AgentTitle`).
struct AgentTitleTests {
    @Test(arguments: [
        ("✳ Hub", "Hub", AgentTitle.Glyph.idle),
        ("◐ fix the login", "fix the login", .busy),
        ("◑ fix the login", "fix the login", .busy),
        ("◓ codex task", "codex task", .busy),
        ("◒ codex task", "codex task", .busy),
        ("⠋ codex task", "codex task", .busy),
        ("⣿ codex task", "codex task", .busy),
        ("  ✳   spaced  ", "spaced", .idle),
    ])
    func aLeadingGlyphIsSplitOff(title: String, name: String, glyph: AgentTitle.Glyph) {
        let parsed = AgentTitle(title: title, fallback: "fallback")
        #expect(parsed.name == name)
        #expect(parsed.glyph == glyph)
    }

    @Test func aTitleWithoutAGlyphIsKept() {
        let parsed = AgentTitle(title: "fix ✳ the login", fallback: "fallback")
        #expect(parsed.name == "fix ✳ the login")
        #expect(parsed.glyph == nil)
        #expect(AgentTitle(title: "\u{2800} blank braille", fallback: "x").glyph == nil, "U+2800 is no spinner")
    }

    @Test func aGlyphOnlyTitleFallsBack() {
        #expect(AgentTitle(title: "✳", fallback: "Supervisor") == AgentTitle(title: "  ✳ ", fallback: "Supervisor"))
        #expect(AgentTitle(title: "◐", fallback: "Supervisor").name == "Supervisor")
        #expect(AgentTitle(title: "◐", fallback: "Supervisor").glyph == .busy)
        #expect(AgentTitle(title: "", fallback: "Claude Code").name == "Claude Code")
    }
}
