/// A hand-written version-2 recording shaped like a short Claude Code session, built only from public-spec sequences
/// (ECMA-48, xterm ctlseqs, the kitty keyboard protocol document) and the fake identity of `FakeSecrets`. No real
/// recording byte is in it. Used by the scrubber, replay comparison, sequence extraction and local-pipeline tests.
enum SyntheticLiveRecording {
    static let size = TermRecordingSize(rows: 24, columns: 80)
    static let resized = TermRecordingSize(rows: 30, columns: 100)

    static func make() -> TermRecording {
        TermRecording(
            program: "kite-session",
            version: "com.example.kite 1.0 (1)",
            size: size,
            recordedDate: "2026-11-06",
            events: events,
            formatVersion: TermRecording.version2
        )
    }

    private static let esc = "\u{1B}"
    private static let bel = "\u{07}"

    private static var events: [TermRecordingEvent] {
        [
            output(0, "\(esc)]0;\(FakeSecrets.mailAddress): ~/project\(bel)\(FakeSecrets.fullName) $ "),
            input(10, "claude\r"),
            output(20, "\(esc)[?2004h\(esc)[?1004h\(esc)[>1u\(esc)[?u\(esc)[>4;2m\(esc)[?25l\(esc)[c\(esc)[>q"),
            output(
                25,
                "\(esc)[?1049h\(esc)[H\(esc)[2J\(esc)[1;38;2;10;20;30mWelcome\(esc)[0m \(FakeSecrets.mailAddress)\r\n"
            ),
            output(
                30,
                "cwd: \(FakeSecrets.home)/project\r\n\(esc)[3;48;5;21mkey\(esc)[m \(FakeSecrets.anthropicKey)\r\n"
            ),
            input(40, "hi\(esc)[13;2u"),
            input(41, "there\(esc)\r"),
            .resize(milliseconds: 50, size: resized),
            output(
                55,
                "\(esc)[?2026h\(esc)[2;1H\(esc)[7m> \(esc)[27m日本\(esc)[K\(esc)[?2026l\(esc)[?2026$p\(esc)]11;?\(bel)"
            ),
            input(60, "\(esc)[200~pasted \(FakeSecrets.secretKey)\(esc)[201~"),
            input(61, "\(esc)[27;2;13~\r\(esc)[I"),
            output(70, "\(esc)[<u\(esc)[?1049l\(esc)[?25h\(esc)[?2004l\(esc)[?1004lbye\r\n"),
        ]
    }

    private static func output(_ milliseconds: Int, _ text: String) -> TermRecordingEvent {
        .output(milliseconds: milliseconds, bytes: Array(text.utf8))
    }

    private static func input(_ milliseconds: Int, _ text: String) -> TermRecordingEvent {
        .input(milliseconds: milliseconds, bytes: Array(text.utf8))
    }
}
