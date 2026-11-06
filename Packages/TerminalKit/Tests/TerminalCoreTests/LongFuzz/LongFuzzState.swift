/// The shared state of a long fuzz run, only touched under the runner's lock: the input each worker is running, which
/// workers have ended, the per-family statistics and the incidents. The first incident stops the run.
struct LongFuzzState: Sendable {
    struct InFlight: Sendable {
        let family: LongFuzzFamily
        let index: Int
        let start: ContinuousClock.Instant
    }

    private(set) var inFlight: [InFlight?]
    /// The round each worker is in (the last one it began): every input of an earlier round has ended.
    private(set) var rounds: [Int]
    private(set) var ended: [Bool]
    private(set) var stats: [LongFuzzFamily: LongFuzzFamilyStats] = [:]
    private(set) var incidents: [LongFuzzIncident] = []
    private(set) var isStopped = false

    init(workers: Int) {
        inFlight = Array(repeating: nil, count: workers)
        rounds = Array(repeating: 0, count: workers)
        ended = Array(repeating: false, count: workers)
    }

    var allEnded: Bool {
        ended.allSatisfy(\.self)
    }

    /// Starts input `index` of `family` (in `round`) on `worker` unless the run is stopped or past `deadline`; then
    /// the worker is marked ended and `false` is returned.
    mutating func begin(
        worker: Int,
        round: Int,
        family: LongFuzzFamily,
        index: Int,
        now: ContinuousClock.Instant,
        deadline: ContinuousClock.Instant
    ) -> Bool {
        guard !isStopped, now < deadline else {
            ended[worker] = true
            return false
        }
        rounds[worker] = round
        inFlight[worker] = InFlight(family: family, index: index, start: now)
        return true
    }

    /// Records the end of `worker`'s input: its time, and a failure or a hang (over `hangThreshold`).
    mutating func finish(worker: Int, time: Duration, violation: String?, hangThreshold: Duration) {
        guard let current = inFlight[worker] else {
            return
        }
        inFlight[worker] = nil
        stats[current.family, default: LongFuzzFamilyStats()].record(time)
        if let violation {
            add(LongFuzzIncident(kind: .failure, family: current.family, index: current.index, detail: violation))
        } else if time > hangThreshold {
            add(LongFuzzIncident(
                kind: .hang, family: current.family, index: current.index,
                detail: "took \(time), limit \(hangThreshold)"
            ))
        }
    }

    /// The watchdog's look: every input in flight longer than `hangThreshold` is a hang. Returns true when one was
    /// found (the run is then stopped; its worker is abandoned).
    mutating func reportStalls(now: ContinuousClock.Instant, hangThreshold: Duration) -> Bool {
        var found = false
        for (worker, current) in inFlight.enumerated() {
            guard let current, now - current.start > hangThreshold else {
                continue
            }
            add(LongFuzzIncident(
                kind: .hang, family: current.family, index: current.index,
                detail: "still running after \(now - current.start), limit \(hangThreshold)"
            ))
            inFlight[worker] = nil
            found = true
        }
        return found
    }

    private mutating func add(_ incident: LongFuzzIncident) {
        incidents.append(incident)
        isStopped = true
    }
}
