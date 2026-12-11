import LiveCheckCore
import Testing

/// CMNAME: the `expect-claude` reading of a terminal's text (`ClaudeLaunchReading`).
struct ClaudeLaunchReadingTests {
    /// The hosted run 48622643347 readout (t1 F2): the settings path wraps the line at 80 columns.
    static let wrapped = """
    cm % claude --settings '/Users/runner/Library/Application Support/com.kite.app.a
    gentcheck/StatusLine/a97aefa6347f.json' --name cm-2
    ✻ Claude Code (Kite live-check stub, not the real tool)
    """

    @Test func theWrappedLineWithASettingsFileShowsTheName() {
        #expect(ClaudeLaunchReading.showsLaunch(of: "cm-2", in: Self.wrapped))
        #expect(!Self.wrapped.contains("claude --name cm-2"), "the old expect-term text never matched it")
    }

    @Test func aLineWithoutASettingsFileShowsTheName() {
        #expect(ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --name cm-2\n✻ Claude Code"))
        #expect(ClaudeLaunchReading.showsLaunch(of: "cm2", in: "cm2 % claude --name cm2 --add-dir /tmp/x"))
    }

    @Test func aWrapInsideAWordOrAtASpaceStillMatches() {
        #expect(ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --settings '/a/b.json' --na\nme cm-2"))
        #expect(ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --settings '/a/b.json'\n--name cm-2"))
    }

    @Test func anotherNameOrALongerNameDoesNotMatch() {
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --name cm\n✻ Claude Code"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --name cm-20"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm", in: "cm % claude --name cm-2"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --name cm-2\n0"))
    }

    @Test func anotherCommandOrAnotherOptionFirstDoesNotMatch() {
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % echo --name cm-2"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % xclaude --name cm-2"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: "cm % claude --resume x --name cm-2"))
        #expect(!ClaudeLaunchReading.showsLaunch(of: "cm-2", in: ""))
    }
}
