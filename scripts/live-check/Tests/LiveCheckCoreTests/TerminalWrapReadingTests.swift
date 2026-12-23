import LiveCheckCore
import Testing

/// `expect-term` and `expect-no-term` over a text wrapped at the terminal's width (`TerminalWrapReading`).
struct TerminalWrapReadingTests {
    /// The text of hosted run 50473986852 (h3-straight) after tg.txt, 80 columns.
    private static let screen = """
    tm3 % /var/folders/5n/5t77mfb93jd7q8v9s6f0dn0m0000gn/T/com.kite.app.agentcheck/a
    gent/fixtures/tm3/ta.txt /var/folders/5n/5t77mfb93jd7q8v9s6f0dn0m0000gn/T/com.ki
    te.app.agentcheck/agent/fixtures/tm3/tc.txt /var/folders/5n/5t77mfb93jd7q8v9s6f0
    dn0m0000gn/T/com.kite.app.agentcheck/agent/fixtures/tm3/te.txt /var/folders/5n/5
    t77mfb93jd7q8v9s6f0dn0m0000gn/T/com.kite.app.agentcheck/agent/fixtures/tm3/tg.tx
    t
    """

    @Test func aPathAcrossAWrapIsShown() {
        #expect(!Self.screen.contains("tm3/tg.txt"), "the old reading missed it")
        #expect(TerminalWrapReading.shows("tm3/tg.txt", in: Self.screen))
        #expect(TerminalWrapReading.shows("tm3/ta.txt", in: Self.screen), "inside one row")
    }

    @Test func aPathThatIsNotThereIsNotShown() {
        for name in ["tm3/tb.txt", "tm3/th.txt", "tm3/sel.txt", "tm3/tg.txt2"] {
            #expect(!TerminalWrapReading.shows(name, in: Self.screen), "\(name)")
        }
    }

    @Test func aShorterRowIsNeverJoined() {
        #expect(!TerminalWrapReading.shows("tm3/tg.txt", in: "% ls tm3/tg.tx\nt\nanother row, the longest one"))
        #expect(!TerminalWrapReading.shows("ab", in: "a\n\nb and more"))
        #expect(!TerminalWrapReading.shows("a", in: ""))
    }
}
