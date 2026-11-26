import Foundation

/// The soak's grep-able lines (G10, `make soak-terminal`): `KITE-SOAK <kind> key=value …`. Numbers and metric names
/// only, never terminal content, paths or environment values (CLAUDE.md §6).
enum SoakReport {
    static let prefix = "KITE-SOAK"
    private static let bytesPerKibibyte = 1024.0
    private static let secondsPerMinute = 60.0

    static func line(_ kind: String, _ fields: [(String, String)]) {
        print("\(prefix) \(kind) " + fields.map { "\($0.0)=\($0.1)" }.joined(separator: " "))
    }

    static func sample(_ sample: SoakSample) {
        let minutes = TermPerfReport.seconds(sample.elapsed) / secondsPerMinute
        line("sample", [
            ("t-min", format(minutes)),
            ("footprint-mib", format(Double(sample.footprintBytes) / TermPerfReport.bytesPerMebibyte)),
            ("gaps-over-threshold", "\(sample.gaps.gapsOverThreshold)"),
            ("max-gap-ms", format(TermPerfReport.milliseconds(sample.gaps.largest))),
            ("beats", "\(sample.gaps.beats)"),
            ("frames", "\(sample.frames.frames)"),
            ("longest-tick-ms", format(TermPerfReport.milliseconds(sample.frames.longestTick))),
        ])
        for stream in sample.streams {
            line("stream", [
                ("t-min", format(minutes)), ("fixture", stream.kind.rawValue),
                ("fed-mib", format(Double(stream.fedBytes) / TermPerfReport.bytesPerMebibyte)),
                ("lines", "\(stream.scrollbackLines)"), ("line-cap", "\(stream.scrollbackLineCap)"),
                ("scrollback-mib", format(Double(stream.scrollbackBytes) / TermPerfReport.bytesPerMebibyte)),
                ("byte-cap-mib", format(Double(stream.scrollbackByteCap) / TermPerfReport.bytesPerMebibyte)),
                ("restore-text-kib", format(Double(stream.restoreTextBytes) / bytesPerKibibyte)),
                ("restore-file-kib", format(Double(stream.restoreFileBytes) / bytesPerKibibyte)),
                ("restore-build-ms", format(TermPerfReport.milliseconds(stream.restoreBuild))),
                ("longest-frame-ms", format(TermPerfReport.milliseconds(stream.longestFrame))),
            ])
        }
    }

    static func worstGaps(_ gaps: [SoakGapRecorder.Gap]) {
        for (rank, gap) in gaps.enumerated() {
            line("gap", [
                ("rank", "\(rank + 1)"),
                ("at-min", format(TermPerfReport.seconds(gap.endedAt) / secondsPerMinute)),
                ("ms", format(TermPerfReport.milliseconds(gap.length))),
            ])
        }
    }

    static func format(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}
