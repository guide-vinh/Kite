@testable import CoreKit
import Foundation
import Testing

/// G4: the typed resume line per agent, and the picker whenever the id is missing or not a UUID.
struct AgentResumeLineTests {
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"

    @Test func claudeResumesItsSessionByID() {
        #expect(AgentResumeLine.line(for: .claude, sessionID: Self.id) == "claude --resume \(Self.id)")
    }

    @Test func codexResumesItsSessionByID() {
        #expect(AgentResumeLine.line(for: .codex, sessionID: Self.id) == "codex resume \(Self.id)")
    }

    @Test func anUppercaseUUIDIsTyped() {
        let upper = Self.id.uppercased()
        #expect(AgentResumeLine.line(for: .claude, sessionID: upper) == "claude --resume \(upper)")
    }

    @Test(arguments: AgentToolKind.allCases)
    func aMissingIDOpensThePicker(kind: AgentToolKind) {
        #expect(AgentResumeLine.line(for: kind, sessionID: nil) == AgentResumeLine.picker(for: kind))
    }

    @Test(arguments: [
        "", "c0de2", "0b6f2c1e4a1d4c3e9a517d2f3e8b9c10", "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c1g",
        "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10; rm -rf ~", "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10\n",
        "$(id)", "'0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c1'", "{0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c}",
    ])
    func anInvalidIDOpensThePicker(id: String) {
        #expect(AgentResumeLine.line(for: .claude, sessionID: id) == "claude --resume")
        #expect(AgentResumeLine.line(for: .codex, sessionID: id) == "codex resume")
    }

    @Test func thePickers() {
        #expect(AgentResumeLine.picker(for: .claude) == "claude --resume")
        #expect(AgentResumeLine.picker(for: .codex) == "codex resume")
    }
}
