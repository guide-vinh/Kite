import Foundation
@testable import TerminalKit
import Testing

/// The text typed for dropped or pasted files (W2, A8): each path one POSIX shell word, joined by one space, one
/// trailing space.
struct TerminalShellEscapingTests {
    @Test(arguments: [
        ("/Users/an/notes.md", "/Users/an/notes.md"),
        ("/tmp/My File.txt", #"/tmp/My\ File.txt"#),
        ("/tmp/it's", #"/tmp/it\'s"#),
        (#"/tmp/say "hi""#, #"/tmp/say\ \"hi\""#),
        ("/tmp/$HOME", #"/tmp/\$HOME"#),
        (#"/tmp/back\slash"#, #"/tmp/back\\slash"#),
        ("/tmp/a&b;c|d", #"/tmp/a\&b\;c\|d"#),
        ("/tmp/(x)[y]{z}", #"/tmp/\(x\)\[y\]\{z\}"#),
        ("/tmp/*?!#~", ##"/tmp/\*\?\!\#\~"##),
        ("/tmp/<a>`b`=c", #"/tmp/\<a\>\`b\`\=c"#),
        ("/tmp/keep.-_+,:@%", "/tmp/keep.-_+,:@%"),
        ("-rf", "-rf"), // A leading `-` is left as is.
        ("/Users/an/Tài liệu/ghi chú.md", #"/Users/an/Tài\ liệu/ghi\ chú.md"#),
        ("/tmp/🙂.png", "/tmp/🙂.png"),
        ("/tmp/line\nbreak", "'/tmp/line\nbreak'"),
        ("/tmp/tab\there it's", "'/tmp/tab\there it'\\''s'"),
    ])
    func escapesOnePath(path: String, expected: String) {
        #expect(TerminalShellEscaping.escaped(path: path) == expected)
    }

    @Test func joinsPathsWithOneSpaceAndEndsWithOne() {
        let text = TerminalShellEscaping.text(forPaths: ["/a b", "/c"])
        #expect(text == #"/a\ b /c "#)
    }

    @Test func fileURLsGiveTheirFullDecodedPaths() {
        let urls = [URL(filePath: "/tmp/My Folder/a.png"), URL(filePath: "/tmp/Ảnh.png")]
        #expect(TerminalShellEscaping.text(forFileURLs: urls) == #"/tmp/My\ Folder/a.png /tmp/Ảnh.png "#)
    }

    @Test func noPathsOrNoFileURLsGiveNothing() throws {
        #expect(TerminalShellEscaping.text(forPaths: []) == nil)
        let web = try #require(URL(string: "https://example.com/a"))
        #expect(TerminalShellEscaping.text(forFileURLs: [web]) == nil)
    }

    /// Every escaped path reads back as the same single word in a real POSIX shell (the system `sh`, an environment
    /// of PATH and a temp HOME only, no rc file): the word is put on its command line as it would be typed.
    @Test(arguments: [
        "/tmp/My File.txt", "/tmp/it's \"q\" $x `y` \\z", "/tmp/Tài liệu/a&b;c", "/tmp/line\nbreak's", "-n",
    ])
    @MainActor
    func shellReadsTheWordBack(path: String) throws {
        let shell = try TerminalTestSupport.systemShell()
        let process = Process()
        process.executableURL = shell
        process.arguments = ["-c", "printf '%s' " + TerminalShellEscaping.escaped(path: path)]
        process.environment = try [
            "PATH": TerminalTestSupport.systemDefaultPath(),
            "HOME": FileManager.default.temporaryDirectory.path(percentEncoded: false),
        ]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        process.waitUntilExit()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        #expect(String(decoding: data, as: UTF8.self) == path)
    }
}
