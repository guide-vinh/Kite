import Foundation

/// The scripted sessions. Every script runs in the temp directory with relative file names, so no path appears in
/// the output. Git scripts are in `SessionScriptCatalog+Git.swift`, htop and fzf in `+Missing.swift`.
enum SessionScriptCatalog {
    static let escape: [UInt8] = [0x1B]
    static let enter = "\r"
    /// The committed vimrc (copied into the temp directory and passed by its relative name).
    static let vimrcName = "minimal.vimrc"
    private static let vimFileName = "notes.txt"
    private static let lessFileName = "long.txt"
    /// Lines of the generated `less` file: well over two screens at the largest size.
    private static let lessLineCount = 200
    /// The line of the `less` file that holds the search target.
    private static let lessMarkerLine = 150
    /// Lines visible at 24 rows (one row is less's prompt) and after one page forward.
    private static let lessFirstPageLastLine = 23
    private static let lessSecondPageLastLine = 46

    static var all: [SessionScript] {
        [vim, less, gitLogPatch, gitDiff, htop, fzf]
    }

    /// vim with the committed minimal vimrc: insert, visual select, `:split`, one resize, `:qa!`.
    static var vim: SessionScript {
        SessionScript(
            name: "vim",
            program: "vim",
            executableName: "vim",
            arguments: ["-u", vimrcName, "-N", "-i", "NONE", "-n", vimFileName],
            setup: { setup in
                try setup.copyFixture(named: vimrcName)
                try setup.write(vimFileText, to: vimFileName)
            },
            steps: [
                .waitForOutput("alpha"), .pause(RecordingTiming.settle),
                .type("Go"), .waitForOutput("INSERT"),
                .type("inserted wavy text"), .pause(RecordingTiming.keyGap),
                .send(escape), .pause(RecordingTiming.settle),
                .type("ggVj"), .waitForOutput("VISUAL LINE"),
                .send(escape), .pause(RecordingTiming.settle),
                .type(":split" + enter), .pause(RecordingTiming.settle),
                .resize(to: RecordingLimits.resizedSize), .pause(RecordingTiming.settle),
                .type(":qa!" + enter),
            ]
        )
    }

    /// less on a generated file longer than the screen: space, `b`, `/` search, `G`, one resize, `q`.
    static var less: SessionScript {
        SessionScript(
            name: "less",
            program: "less",
            executableName: "less",
            arguments: [lessFileName],
            setup: { setup in try setup.write(lessFileText, to: lessFileName) },
            steps: [
                .waitForOutput(lessLine(lessFirstPageLastLine)), .pause(RecordingTiming.settle),
                .type(" "), .waitForOutput(lessLine(lessSecondPageLastLine)),
                .type("b"), .pause(RecordingTiming.settle),
                .type("/marker" + enter), .waitForOutput(lessLine(lessMarkerLine)),
                .type("G"), .waitForOutput(lessLine(lessLineCount)), .pause(RecordingTiming.settle),
                .resize(to: RecordingLimits.resizedSize), .pause(RecordingTiming.settle),
                .type("q"),
            ]
        )
    }

    private static var vimFileText: String {
        [
            "alpha line for the Kite vim session",
            "beta line with a wavy word",
            "gamma line",
            "delta line",
            "epsilon line",
        ].joined(separator: "\n") + "\n"
    }

    /// `line 001` … `line 200`; the marker line has the search target.
    private static var lessFileText: String {
        (1 ... lessLineCount).map { number in
            number == lessMarkerLine ? "\(lessLine(number)) marker" : "\(lessLine(number)) of the generated text"
        }.joined(separator: "\n") + "\n"
    }

    private static func lessLine(_ number: Int) -> String {
        "line " + String(format: "%03d", number)
    }
}
