import Testing
@testable import LiveCheckCore

struct Audit3KeySpecTests {
    @Test func parsesModifiersAndAliases() {
        #expect(Audit3KeySpec.parse("cmd+shift+o") == KeyStroke(.o, [.command, .shift]))
        #expect(Audit3KeySpec.parse("down") == KeyStroke(.downArrow))
        #expect(Audit3KeySpec.parse("esc") == KeyStroke(.escape))
        #expect(Audit3KeySpec.parse("cmd+`") == KeyStroke(.grave, [.command]))
        #expect(Audit3KeySpec.parse("ctrl+cmd+t") == KeyStroke(.t, [.command, .control]))
    }

    @Test func refusesUnknownParts() {
        #expect(Audit3KeySpec.parse("hyper+a") == nil)
        #expect(Audit3KeySpec.parse("cmd+") == nil)
        #expect(Audit3KeySpec.parse("nosuchkey") == nil)
    }
}
