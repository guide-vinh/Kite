import LiveCheckCore
import Testing

/// IDLEWIN: the idle window's check list, its order and estimates, the "needs idle" steps and the touch watch.
struct IdleWindowTests {
    static let ids = ["IW.cycle", "IW.edit", "IW.ctx", "IW.term", "IW.chatdrop", "IW.hunk"]
    static let withManualParts = ["IW.edit", "IW.chatdrop"]

    let catalog = CheckCatalog()

    @Test func theChecksComeLast() {
        #expect(Array(catalog.ids.dropLast(SplitTests.ids.count + 1).suffix(Self.ids.count)) == Self.ids)
    }

    @Test func everyIdleRowIsInTheCatalog() {
        let rows = CheckCatalog.idleWindowPointerRows + CheckCatalog.idleWindowRows
        #expect(catalog.selection(rows).unknown.isEmpty)
        #expect(Set(rows).count == rows.count)
        #expect(rows.allSatisfy { CheckInputNeed.of($0) == .needsInput })
    }

    /// The run goes in catalog order; it must equal the importance order (terminal keys before the IW rows).
    @Test func catalogOrderKeepsTheImportanceOrder() {
        #expect(catalog.selection(CheckCatalog.idleWindowRows).checks.map(\.id) == CheckCatalog.idleWindowRows)
        #expect(CheckCatalog.expandingGroups([CheckCatalog.idleWindowGroup]) == CheckCatalog.idleWindowRows)
        #expect(CheckCatalog.idleWindowPointerRows.first == "DT.pointer")
    }

    @Test func checksIdleParses() throws {
        let parser = CommandLineParser(catalog: CheckCatalog())
        let command = try parser.parse(["run", "--app", "/a/Kite.app", "--lock-owner", "o", "--checks", "idle"])
        #expect(command.checks == CheckCatalog.idleWindowRows)
    }

    @Test func everyRowHasAnEstimateAndTheWindowStaysShort() {
        let rows = CheckCatalog.idleWindowPointerRows + CheckCatalog.idleWindowRows
        #expect(rows.allSatisfy { (CheckCatalog.idleWindowEstimates[$0] ?? 0) > 0 })
        #expect(Set(CheckCatalog.idleWindowEstimates.keys) == Set(rows))
        let total = rows.compactMap { CheckCatalog.idleWindowEstimates[$0] }.reduce(0, +)
        // SP.edge, SP.keys and TT.fullscreen (integ21), TT.fsrestore (MAXRESTORE, 60 s), IW.hunk (20 s) and TT.imagelink
        // (IMGLINK, 50 s) joined; together they passed 7 min (467 s).
        #expect(total <= 8 * 60)
    }

    @Test func realKeysAndContextMenusNeedIdle() {
        for step in [BackgroundInput.Step.realKey("⌘Z"), .contextMenu, .activeCopy("a bell")] {
            let reason = BackgroundInput.needsIdleReason(step)
            #expect(reason?.hasPrefix(BackgroundInput.needsIdlePrefix) == true)
        }
    }

    // MARK: Touch watch

    static let home = (x: 100.0, y: 200.0)

    static func sample(at seconds: Double, cursor: (x: Double, y: Double) = home, last: [String: Double] = [:])
        -> TouchWatchPolicy.Sample
    {
        let quiet = Dictionary(uniqueKeysWithValues: (TouchWatchPolicy.keyKinds + TouchWatchPolicy.pointerKinds)
            .map { ($0, seconds + 30) })
        return TouchWatchPolicy.Sample(
            secondsSinceStart: seconds, cursor: cursor, secondsSinceLast: quiet.merging(last) { $1 }
        )
    }

    @Test func quietMacIsUntouched() {
        let policy = TouchWatchPolicy(watchesPointer: true, startCursor: Self.home)
        #expect(policy.touch(in: Self.sample(at: 5)) == nil)
        #expect(policy.touch(in: Self.sample(at: 5, cursor: (101, 201))) == nil)
    }

    @Test func aKeyAfterTheStartIsATouch() {
        let policy = TouchWatchPolicy(watchesPointer: false, startCursor: Self.home)
        #expect(policy.touch(in: Self.sample(at: 5, last: ["key": 1])) != nil)
        #expect(policy.touch(in: Self.sample(at: 5, last: ["modifier key": 0.5])) != nil)
        // A key before the start (within the slack) is not one.
        #expect(policy.touch(in: Self.sample(at: 5, last: ["key": 4.9])) == nil)
    }

    @Test func pointerCountsOnlyWithThePointerGuard() {
        let moved = Self.sample(at: 5, cursor: (140, 200), last: ["mouse down": 1])
        #expect(TouchWatchPolicy(watchesPointer: false, startCursor: Self.home).touch(in: moved) == nil)
        let guarded = TouchWatchPolicy(watchesPointer: true, startCursor: Self.home)
        #expect(guarded.touch(in: moved) != nil)
        #expect(guarded.touch(in: Self.sample(at: 5, cursor: (140, 200)))?.contains("cursor") == true)
    }
}
