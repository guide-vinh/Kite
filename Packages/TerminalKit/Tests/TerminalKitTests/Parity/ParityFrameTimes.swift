/// The per-frame times of one view run of the parity stream (brief KE-B), in milliseconds of the main thread's own
/// CPU time (`TermPerfThreadTimes.currentThreadSeconds`): `feed` is the chunk going into the engine, `render` is
/// everything after it up to the end of the frame's drawing (see the drivers for what each engine's includes).
/// `onMain` says which of the two run on the main thread in the app: SwiftTerm both (its `LocalProcess` reads on
/// the main queue), Kite only `render` (its pump feeds the engine on the PTY reader thread).
struct ParityFrameTimes {
    enum Phase: String, CaseIterable {
        case feed
        case render
        case main
        case frame
    }

    let feedRunsOnMain: Bool
    private(set) var feed: [Double] = []
    private(set) var render: [Double] = []

    init(feedRunsOnMain: Bool) {
        self.feedRunsOnMain = feedRunsOnMain
    }

    mutating func append(feed: Double, render: Double) {
        self.feed.append(feed)
        self.render.append(render)
    }

    func values(_ phase: Phase) -> [Double] {
        switch phase {
        case .feed: feed
        case .render: render
        case .frame: zip(feed, render).map(+)
        case .main: feedRunsOnMain ? zip(feed, render).map(+) : render
        }
    }

    /// `<phase>-median-ms`, `-p99-ms`, `-max-ms` and `-total-s` for every phase.
    var fields: [(String, Double)] {
        Phase.allCases.flatMap { phase -> [(String, Double)] in
            let values = values(phase)
            let total = values.reduce(0, +) / Self.millisecondsPerSecond
            return [
                ("\(phase.rawValue)-median-ms", TermPerfReport.median(values)),
                ("\(phase.rawValue)-p99-ms", TermPerfReport.p99(values)),
                ("\(phase.rawValue)-max-ms", values.max() ?? 0),
                ("\(phase.rawValue)-total-s", total),
            ]
        }
    }

    static let millisecondsPerSecond = 1000.0

    /// The calling thread's CPU time so far, ms (0 when it cannot be read; the run then records an issue).
    static func threadMilliseconds() -> Double {
        (TermPerfThreadTimes.currentThreadSeconds() ?? 0) * millisecondsPerSecond
    }
}
