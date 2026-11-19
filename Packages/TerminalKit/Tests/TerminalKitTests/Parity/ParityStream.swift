import TerminalCore

/// The engine parity stream (brief KE-B): one seeded Claude Code-like byte stream, ≥ `minimumByteCount` bytes, at
/// 120 × 40, built in the test from `ClaudeStyleFixture` pieces (nothing checked in, nothing recorded). Each frame is
/// one chunk, fed as is to both engines (every frame is smaller than `PTYLimits.readChunk`).
///
/// - `classic` (Ink on the normal screen, SEL1 "What Claude Code sends"): frame 0 is the welcome box and the live
///   region; every later frame, inside `?2026h … ?2026l`, erases the live region (EL + CUU, then CHA), writes the new
///   transcript rows (none in half of the frames, 1–8 in 30 %, a burst of 15–60 in 20 %) and the live region again,
///   CR LF between rows.
/// - `fullscreen` (the alternate-screen renderer): frame 0 turns on 1049, mouse 1000 / 1002 / 1003 / 1006 and hides
///   the cursor; every frame, inside `?2026h … ?2026l`, repaints all 40 rows (CUP, the row's SGR and text, EL); in
///   30 % of the frames the transcript area (rows 1–34) first scrolls 1–4 rows with DECSTBM + LF, otherwise 0–2 rows
///   are added without a scroll.
struct ParityStream: Sendable {
    enum Shape: String, CaseIterable, Sendable {
        case classic
        case fullscreen
    }

    static let columns = 120
    static let rows = 40
    static let scrollbackLines = TerminalDefaults.scrollbackLines
    /// 20 MB (10^6 bytes each); the last frame may go past it.
    static let minimumByteCount = 20 * 1_000_000
    static let seed: UInt64 = 0x0CE_B0CE_B0
    static let classicStream = ParityStream(.classic)
    static let fullscreenStream = ParityStream(.fullscreen)

    private static let quietFrames: UInt64 = 5
    private static let shortFrames: UInt64 = 8
    private static let frameKinds: UInt64 = 10
    private static let shortRows: UInt64 = 8
    private static let burstRows: UInt64 = 46
    private static let burstMinimum = 15
    private static let scrollFrames: UInt64 = 3
    private static let maxScrolledRows: UInt64 = 4
    private static let maxAddedRows: UInt64 = 3
    private static let mouseModes = ["1000", "1002", "1003", "1006"]

    let shape: Shape
    let frames: [[UInt8]]
    let counts: [ParityByteKind: Int]
    let byteCount: Int

    static func stream(_ shape: Shape) -> ParityStream {
        switch shape {
        case .classic: classicStream
        case .fullscreen: fullscreenStream
        }
    }

    init(_ shape: Shape) {
        var writer = ParityStreamWriter()
        var transcript = ParityTranscript(seed: Self.seed)
        switch shape {
        case .classic: Self.writeClassic(&writer, &transcript)
        case .fullscreen: Self.writeFullscreen(&writer, &transcript)
        }
        self.shape = shape
        frames = writer.frames
        counts = writer.counts
        byteCount = writer.byteCount
    }

    /// `kind=bytes` for every kind, then the frame count and the bytes per frame.
    var mixDescription: String {
        let kinds = ParityByteKind.allCases.map { "\($0.rawValue)=\(counts[$0] ?? 0)" }.joined(separator: " ")
        return "\(kinds) frames=\(frames.count) largest-frame=\(frames.map(\.count).max() ?? 0)"
    }

    private static func writeLive(_ writer: inout ParityStreamWriter, tick: Int) {
        for row in ParityLiveRegion.rows(tick: tick) {
            writer.write(row)
            writer.newline()
        }
    }

    private static func writeClassic(_ writer: inout ParityStreamWriter, _ transcript: inout ParityTranscript) {
        writer.append(.decMode, AgentSequences.beginSynchronized + AgentSequences.hideCursor)
        for line in ClaudeStyleFixture.welcome + ClaudeStyleFixture.transcript {
            writer.write(ParityLine(line))
            writer.newline()
        }
        writeLive(&writer, tick: 0)
        writer.append(.decMode, AgentSequences.endSynchronized)
        writer.endFrame()
        var tick = 0
        while writer.byteCount < minimumByteCount {
            tick += 1
            writer.append(.decMode, AgentSequences.beginSynchronized)
            writer.append(.cursorErase, AgentSequences.eraseLines(ParityLiveRegion.rowCount + 1))
            for _ in 0 ..< classicNewRows(&transcript) {
                writer.write(transcript.row())
                writer.newline()
            }
            writeLive(&writer, tick: tick)
            writer.append(.decMode, AgentSequences.endSynchronized)
            writer.endFrame()
        }
    }

    private static func classicNewRows(_ transcript: inout ParityTranscript) -> Int {
        let kind = transcript.next(frameKinds)
        if kind < quietFrames {
            return 0
        }
        if kind < shortFrames {
            return 1 + Int(transcript.next(shortRows))
        }
        return burstMinimum + Int(transcript.next(burstRows))
    }

    private static func writeFullscreen(_ writer: inout ParityStreamWriter, _ transcript: inout ParityTranscript) {
        let area = rows - ParityLiveRegion.rowCount
        var shown = Array(repeating: ParityLine.blank, count: area)
        let modes = AgentSequences.alternateScreenOn + mouseModes.map { AgentSequences.csi + "?\($0)h" }.joined()
        writer.append(.decMode, modes + AgentSequences.hideCursor)
        var tick = 0
        while writer.byteCount < minimumByteCount {
            writer.append(.decMode, AgentSequences.beginSynchronized)
            var added = Int(transcript.next(maxAddedRows))
            if tick > 0, transcript.next(frameKinds) < scrollFrames {
                added = 1 + Int(transcript.next(maxScrolledRows))
                writer.append(.scrollRegion, AgentSequences.scrollRegion(top: 1, bottom: area))
                writer.append(.cursorErase, AgentSequences.position(row: area, column: 1))
                writer.append(.lineBreak, String(repeating: "\n", count: added))
                writer.append(.scrollRegion, AgentSequences.resetScrollRegion)
            }
            for _ in 0 ..< added {
                shown.append(transcript.row())
            }
            shown.removeFirst(shown.count - area)
            for (index, line) in (shown + ParityLiveRegion.rows(tick: tick)).enumerated() {
                writer.append(.cursorErase, AgentSequences.position(row: index + 1, column: 1))
                writer.write(line)
                writer.append(.cursorErase, AgentSequences.csi + "K")
            }
            writer.append(.decMode, AgentSequences.endSynchronized)
            writer.endFrame()
            tick += 1
        }
    }
}
