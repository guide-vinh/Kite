import Foundation
import LiveCheckCore

/// The state of one V1.switch8 run: tickers in p1…p7 (p8 rings the bell first, then ticks too), the switch
/// measurements per method, ticker counts, screenshot notes, and the findings that fail the check.
@MainActor
final class V1Switch8Run {
    let workspace: V1Workspace
    let names: [String]
    private(set) var startCounts: [String: Int] = [:]
    private(set) var results: [V1SwitchMethod: [V1SwitchProbe.Result]] = [:]
    private(set) var findings: [String] = []
    private(set) var evidence: [String] = []
    private(set) var screenshotNotes: [String] = []
    private(set) var screenshotCount = 0

    init(workspace: V1Workspace, names: [String]) {
        self.workspace = workspace
        self.names = names
    }

    var context: CheckContext {
        workspace.context
    }

    // MARK: Setup

    /// Starts a ticker in every project but the last; in the last one a bell after `Timing.bellDelayArgument`
    /// seconds then a ticker, and switches away at once: the last tile must get the "a terminal needs you" mark in the
    /// background (step 50 A3).
    func startTickers() async throws {
        for name in names.dropLast() {
            try await workspace.show(name)
            try await startTicker(name, prefix: "")
        }
        guard let bellProject = names.last, let first = names.first else { return }
        try await workspace.show(bellProject)
        try await workspace
            .run("sleep \(Timing.bellDelayArgument); printf '\\a'; " + V1Ticker.command(tag: bellProject))
        try await workspace.show(first)
        let rang = try await Waiter.until(timeout: Timing.bellWait) {
            workspace.frontWindow.flatMap { workspace.tileState(bellProject, in: $0) }?.attention == .needsYou
        }
        let value = workspace.frontWindow.flatMap { workspace.tile(bellProject, in: $0) }?.valueText ?? "none"
        record(rang, "bell mark on background project \(bellProject): tile value \"\(value)\"")
        await shot("after the bell in \(bellProject)")
        try await workspace.show(bellProject)
        startCounts[bellProject] = try await count(bellProject)
    }

    private func startTicker(_ name: String, prefix: String) async throws {
        try await workspace.run(prefix + V1Ticker.command(tag: name))
        guard try await workspace.waitForText({ V1Ticker.lastCount(in: $0, tag: name) != nil }) else {
            throw V1CheckError.timedOut("ticker output V1-\(name) <n> in \(name)'s terminal")
        }
        startCounts[name] = V1Ticker.lastCount(in: workspace.terminalText, tag: name)
    }

    /// The shown project's ticker count (waits for one to show).
    func count(_ name: String) async throws -> Int {
        _ = try await workspace.waitForText { V1Ticker.lastCount(in: $0, tag: name) != nil }
        guard let value = V1Ticker.lastCount(in: workspace.terminalText, tag: name) else {
            throw V1CheckError.notFound("ticker output V1-\(name) <n> in \(name)'s terminal")
        }
        return value
    }

    // MARK: Measuring

    /// `Limits.v1SwitchesPerMethod` switches per method, each to the next project in rail order.
    func measureAll() async throws {
        var position = 0
        for method in V1SwitchMethod.allCases {
            for _ in 0 ..< Limits.v1SwitchesPerMethod {
                position = (position + 1) % names.count
                let target = names[position]
                let start = try await method.perform(to: target, index: position, in: workspace)
                let result = try await V1SwitchProbe(workspace: workspace).measure(target: target, since: start)
                results[method, default: []].append(result)
                if result.content == nil {
                    record(false, "\(method.rawValue) to \(target): not shown within \(Timing.switchTimeout)")
                    try await workspace.show(target)
                }
                await shot("\(method.rawValue) → \(target)")
            }
        }
    }

    // MARK: Running in the background

    /// One project's ticker advances while another project is shown for `Timing.backgroundRun`.
    func checkBackgroundRun() async throws {
        guard let first = names.first, let second = names.dropFirst().first else { return }
        try await workspace.show(first)
        let before = try await count(first)
        try await workspace.show(second)
        try await Waiter.pause(Timing.backgroundRun)
        try await workspace.show(first)
        let after = try await count(first)
        record(
            after > before + 1,
            "\(first) ticked in the background: \(before) → \(after) over \(Timing.backgroundRun)"
        )
    }

    /// Every project's ticker is past its start count (it kept running through all switches).
    func checkAllAdvanced() async throws {
        var lines: [String] = []
        var allAdvanced = true
        for name in names {
            try await workspace.show(name)
            let now = try await count(name)
            let start = startCounts[name] ?? Int.max
            allAdvanced = allAdvanced && now > start
            lines.append("\(name) \(start)→\(now)")
        }
        record(allAdvanced, "tickers kept running: " + lines.joined(separator: ", "))
    }

    // MARK: Evidence

    func record(_ ok: Bool, _ text: String) {
        evidence.append(text)
        if !ok {
            findings.append(text)
        }
    }

    func shot(_ label: String) async {
        let result = await context.screenshot()
        screenshotCount += 1
        if let note = result.note {
            screenshotNotes.append("\(label): \(note)")
        }
        context.log("screenshot \(result.url?.lastPathComponent ?? "-") (\(label))")
    }
}
