import Foundation
import UX1CheckCore

/// Pass rules, latency stats, key chords, focus classification.
enum SelfTestRules {
    static func sub(_ status: CheckStatus) -> SubResult {
        SubResult(id: "x", status: status, reason: "")
    }

    static let cases: [SelfTest.Case] = [
        .init(name: "a check is as bad as its worst part; no part = blocked") { f in
            expect(PassRules.aggregate([sub(.pass), sub(.needs)]) == .needs, "needs over pass", &f)
            expect(PassRules.aggregate([sub(.needs), sub(.blocked)]) == .blocked, "blocked over needs", &f)
            expect(PassRules.aggregate([sub(.blocked), sub(.fail), sub(.pass)]) == .fail, "fail over all", &f)
            expect(PassRules.aggregate([sub(.pass)]) == .pass, "pass", &f)
            expect(PassRules.aggregate([]) == .blocked, "empty", &f)
        },
        .init(name: "latency rule: median within the 100 ms budget") { f in
            expect(PassRules.latency("t", what: "w", samples: [40, 60, 300]).status == .pass, "median 60", &f)
            expect(PassRules.latency("t", what: "w", samples: [90, 110, 120]).status == .fail, "median 110", &f)
            expect(PassRules.latency("t", what: "w", samples: [100]).status == .pass, "exactly the budget", &f)
        },
        .init(name: "latency rule: a click with no result fails, even with a fast median") { f in
            let result = PassRules.latency("t", what: "w", samples: [10, nil, 12])
            expect(result.status == .fail && result.reason.contains("1 of 3"), result.reason, &f)
            expect(PassRules.latency("t", what: "w", samples: [nil]).status == .fail, "only misses", &f)
            expect(PassRules.latency("t", what: "w", samples: []).status == .fail, "no sample", &f)
        },
        .init(name: "latency rule: a probe too slow to time the budget blocks instead of judging") { f in
            let slow = PassRules.latency("t", what: "w", timed: [TimedSample(millis: 30, probeCost: 40)])
            expect(slow.status == .blocked, "probe 40 ms > 25 ms: \(slow.status)", &f)
            let fine = PassRules.latency("t", what: "w", timed: [TimedSample(millis: 30, probeCost: 3)])
            expect(fine.status == .pass && fine.reason.contains("probe cost"), fine.reason, &f)
            let over = PassRules.latency("t", what: "w", timed: [TimedSample(millis: 180, probeCost: 3)])
            expect(over.status == .fail && over.millis == [180], "over budget recorded", &f)
        },
        .init(name: "latency stats: median, p90, max") { f in
            guard let odd = LatencyStats([5, 1, 3]), let even = LatencyStats([1, 2, 3, 4]),
                  let ten = LatencyStats((1 ... 10).map(Double.init)) else { return f.append("nil stats") }
            expect(odd.median == 3 && odd.max == 5, "odd \(odd.text)", &f)
            expect(even.median == 2.5, "even \(even.text)", &f)
            expect(ten.p90 == 9 && ten.max == 10, "p90 \(ten.text)", &f)
            expect(LatencyStats([]) == nil, "empty", &f)
        },
        .init(name: "counted hits: all or fail") { f in
            expect(PassRules.allHits("t", what: "w", expected: 10, observed: 10).status == .pass, "10/10", &f)
            expect(PassRules.allHits("t", what: "w", expected: 10, observed: 9).status == .fail, "9/10", &f)
            expect(PassRules.allHits("t", what: "w", expected: 3, observed: 4).status == .fail, "too many", &f)
        },
        .init(name: "focus rule and typed-text rule") { f in
            expect(
                PassRules.focus("t", what: "w", observed: .terminal, allowed: [.terminal, .list]).status == .pass,
                "ok",
                &f
            )
            expect(PassRules.focus("t", what: "w", observed: .none, allowed: [.terminal]).status == .fail, "nobody", &f)
            let reached = PassRules.typed("t", what: "w", text: "zz", target: ("abc", "abzzc"), forbidden: ("$ ", "$ "))
            expect(reached.status == .pass, "reached", &f)
            let leaked = PassRules.typed("t", what: "w", text: "zz", target: ("a", "azz"), forbidden: ("$ ", "$ zz"))
            expect(leaked.status == .fail, "leaked to the terminal", &f)
            expect(
                PassRules.typed("t", what: "w", text: "zz", target: ("zz", "zz")).status == .fail,
                "already there",
                &f
            )
            expect(PassRules.typed("t", what: "w", text: "zz", target: ("a", nil)).status == .fail, "unreadable", &f)
        },
        .init(name: "kept value within tolerance; unreadable blocks") { f in
            expect(
                PassRules.kept("t", what: "w", before: 0.5, after: 0.505, tolerance: 0.01).status == .pass,
                "kept",
                &f
            )
            expect(PassRules.kept("t", what: "w", before: 0.5, after: 0, tolerance: 0.01).status == .fail, "reset", &f)
            expect(PassRules.kept("t", what: "w", before: nil, after: 0, tolerance: 0.01).status == .blocked, "nil", &f)
        },
        .init(name: "menu key chords: command implied, bit 8 = no command, virtual key first") { f in
            expect(
                KeyChord.fromMenu(cmdChar: "1", virtualKey: nil, modifiers: 0) == KeyChord(keyCode: 18, command: true),
                "⌘1",
                &f
            )
            expect(KeyChord.fromMenu(cmdChar: "T", virtualKey: nil, modifiers: 0)?.keyCode == 17, "⌘T, upper case", &f)
            expect(
                KeyChord.fromMenu(cmdChar: "k", virtualKey: nil, modifiers: 1 | 4)
                    == KeyChord(keyCode: 40, command: true, shift: true, control: true),
                "⌃⇧⌘K",
                &f
            )
            expect(KeyChord.fromMenu(cmdChar: "x", virtualKey: nil, modifiers: 8)?.command == false, "no command", &f)
            expect(KeyChord.fromMenu(cmdChar: "x", virtualKey: 122, modifiers: 0)?.keyCode == 122, "F1 virtual key", &f)
            expect(KeyChord.fromMenu(cmdChar: "é", virtualKey: nil, modifiers: 0) == nil, "unmapped", &f)
        },
        .init(name: "focus classifier uses the copy's English AX labels") { f in
            expect(
                FocusClassifier.classify(AXNode(role: "AXTextArea", description: "Terminal")) == .terminal,
                "terminal",
                &f
            )
            expect(FocusClassifier.classify(AXNode(role: "AXTextArea", description: "Editor")) == .editor, "editor", &f)
            expect(
                FocusClassifier.classify(AXNode(role: "AXTextArea", description: "Commit message")) == .commitField,
                "commit",
                &f
            )
            expect(FocusClassifier.classify(AXNode(role: "AXTextArea", description: "")) == .other, "unknown area", &f)
            expect(FocusClassifier.classify(AXNode(role: "AXOutline")) == .list, "outline", &f)
            expect(FocusClassifier.classify(AXNode(role: "AXWindow")) == .none, "window", &f)
            expect(FocusClassifier.classify(nil) == .none, "nothing", &f)
        },
        .init(name: "result files: exit codes and one TSV line per part") { f in
            let pass = CheckOutcome(id: "L1", title: "t", subs: [sub(.pass)])
            let needs = CheckOutcome(id: "L2", title: "t", subs: [sub(.needs)])
            let fail = CheckOutcome(id: "L3", title: "t", subs: [sub(.fail)])
            expect(ResultFormat.exitCode([pass], stopped: false) == 0, "all pass", &f)
            expect(ResultFormat.exitCode([pass, needs], stopped: false) == 3, "needs", &f)
            expect(ResultFormat.exitCode([pass, needs], stopped: true) == 2, "stopped", &f)
            expect(ResultFormat.exitCode([needs, fail], stopped: true) == 1, "fail first", &f)
            let line = ResultFormat.tsvLines(CheckOutcome(id: "L7", title: "t", subs: [
                SubResult(id: "L7a", status: .fail, reason: "a\tb\nc", millis: [12.34, 5]),
            ]))
            expect(line == ["L7\tL7a\tfail\t12.3,5.0\ta b c"], "\(line)", &f)
        },
    ]
}
