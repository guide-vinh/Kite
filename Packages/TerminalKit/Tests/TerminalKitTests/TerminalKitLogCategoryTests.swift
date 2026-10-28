import CoreKit
import TerminalKit
import Testing

struct TerminalKitLogCategoryTests {
    @Test func categoryIsNamedAfterKit() {
        #expect(LogCategory.terminalKit.name == "TerminalKit")
    }
}
