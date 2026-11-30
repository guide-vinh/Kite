import Testing

/// The test support that bounds the git processes alive at once (`SlotLimitedProcessRunner`).
struct ProcessSlotsTests {
    private actor Gauge {
        private(set) var current = 0
        private(set) var peak = 0
        private(set) var finished = 0

        func enter() {
            current += 1
            peak = max(peak, current)
        }

        func leave() {
            current -= 1
            finished += 1
        }
    }

    @Test func neverHandsOutMoreSlotsThanItsLimitAndServesEveryCaller() async {
        let limit = 2
        let callers = 12
        let slots = ProcessSlots(limit: limit)
        let gauge = Gauge()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0 ..< callers {
                group.addTask {
                    await slots.acquire()
                    await gauge.enter()
                    await Task.yield()
                    await gauge.leave()
                    await slots.release()
                }
            }
        }
        #expect(await gauge.peak <= limit)
        #expect(await gauge.finished == callers)
    }
}
