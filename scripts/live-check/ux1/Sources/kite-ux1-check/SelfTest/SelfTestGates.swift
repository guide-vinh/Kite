import CoreGraphics
import Foundation
import UX1CheckCore

/// Go-file gate, frontmost guard, focus-loss budget, plist rename, path safety.
enum SelfTestGates {
    static let goPath = "/repo/build/live-check/UX1.go"
    static let copy = FrontmostGuard(copyPID: 42, copyBundleID: BundleRename.copyBundleID)

    static let cases: [SelfTest.Case] = [
        .init(name: "go gate refuses when the go file is absent") { f in
            guard case let .refuse(why) = GoGate.decide(path: goPath, exists: false) else { return f.append("went") }
            expect(why.contains("never"), "reason says the tool never creates it: \(why)", &f)
        },
        .init(name: "go gate goes only for build/live-check/UX1.go that exists") { f in
            expect(GoGate.decide(path: goPath, exists: true) == .go, "present file", &f)
            expect(GoGate.decide(path: "/repo/build/live-check/UX1.txt", exists: true) != .go, "wrong name", &f)
            expect(GoGate.decide(path: "/repo/docs/slp/go/UX1.go", exists: true) != .go, "wrong folder", &f)
            expect(GoGate.decide(path: "/repo/build/live-check/x/../UX1.go", exists: true) == .go, "standardized", &f)
        },
        .init(name: "frontmost guard allows only the copy (PID and bundle id)") { f in
            expect(copy.decide(frontPID: 42, frontBundleID: BundleRename.copyBundleID) == .allow, "copy", &f)
            expect(copy.decide(frontPID: 7, frontBundleID: BundleRename.userBundleID) != .allow, "user's Kite", &f)
            expect(copy.decide(frontPID: 42, frontBundleID: BundleRename.userBundleID) != .allow, "pid reuse", &f)
            expect(copy.decide(frontPID: 43, frontBundleID: BundleRename.copyBundleID) != .allow, "other copy", &f)
            expect(copy.decide(frontPID: nil, frontBundleID: nil) != .allow, "nobody frontmost", &f)
        },
        .init(name: "frontmost guard checks the window under a click point") { f in
            expect(
                copy
                    .decide(frontPID: 42, frontBundleID: BundleRename.copyBundleID, topmostPIDAtPoint: .some(42)) ==
                    .allow,
                "copy's window",
                &f
            )
            expect(
                copy
                    .decide(frontPID: 42, frontBundleID: BundleRename.copyBundleID, topmostPIDAtPoint: .some(9)) !=
                    .allow,
                "another app's window over the point",
                &f
            )
            expect(
                copy
                    .decide(frontPID: 42, frontBundleID: BundleRename.copyBundleID, topmostPIDAtPoint: .some(nil)) !=
                    .allow,
                "no window at the point",
                &f
            )
        },
        .init(name: "frontmost guard allows the tool itself only when set (L6, L9d)") { f in
            var guarded = copy
            expect(guarded.decide(frontPID: 5, frontBundleID: nil) != .allow, "tool frontmost, not allowed", &f)
            guarded.extraFrontmostPID = 5
            expect(
                guarded.decide(frontPID: 5, frontBundleID: nil, topmostPIDAtPoint: .some(42)) == .allow,
                "allowed",
                &f
            )
            expect(
                guarded.decide(frontPID: 5, frontBundleID: nil, topmostPIDAtPoint: .some(5)) != .allow,
                "still the copy's window under the point",
                &f
            )
        },
        .init(name: "topmost window owner: front to back, transparent and overlay layers skipped") { f in
            let point = CGPoint(x: 50, y: 50)
            let rect = CGRect(x: 0, y: 0, width: 100, height: 100)
            let windows = [ScreenWindow(ownerPID: 1, layer: 2000, bounds: rect, alpha: 1),
                           ScreenWindow(ownerPID: 2, layer: 0, bounds: rect, alpha: 0),
                           ScreenWindow(
                               ownerPID: 3,
                               layer: 0,
                               bounds: CGRect(x: 200, y: 0, width: 9, height: 9),
                               alpha: 1
                           ),
                           ScreenWindow(ownerPID: 42, layer: 0, bounds: rect, alpha: 1),
                           ScreenWindow(ownerPID: 4, layer: 0, bounds: rect, alpha: 1)]
            expect(ScreenWindow.topmostOwner(at: point, in: windows) == 42, "copy is topmost", &f)
            expect(ScreenWindow.topmostOwner(at: CGPoint(x: 500, y: 500), in: windows) == nil, "nothing there", &f)
        },
        .init(name: "three focus losses end the run") { f in
            var budget = FocusLossBudget()
            expect(!budget.record("a"), "first", &f)
            expect(!budget.record("b"), "second", &f)
            expect(budget.record("c") && budget.isExhausted, "third ends", &f)
        },
        .init(name: "plist rename plan sets id, names and executable") { f in
            let source = ["CFBundleExecutable": "Kite", "CFBundleIdentifier": BundleRename.userBundleID]
            guard let plan = try? BundleRename.plan(source: source) else { return f.append("no plan") }
            expect(plan.oldExecutable == "Kite", "old exe", &f)
            let values = Dictionary(uniqueKeysWithValues: plan.values.map { ($0.key, $0.value) })
            expect(values["CFBundleIdentifier"] == BundleRename.copyBundleID, "bundle id", &f)
            for key in ["CFBundleExecutable", "CFBundleName", "CFBundleDisplayName"] {
                expect(values[key] == BundleRename.copyExecutable, "\(key)", &f)
            }
            expect(
                BundleRename.copyExecutable != "Kite" && BundleRename.copyBundleID != BundleRename.userBundleID,
                "copy names differ from the user's app",
                &f
            )
        },
        .init(name: "plist rename refuses odd sources") { f in
            expect((try? BundleRename.plan(source: ["CFBundleIdentifier": "com.kite.app"])) == nil, "no exe", &f)
            expect(
                (try? BundleRename.plan(source: ["CFBundleExecutable": "X", "CFBundleIdentifier": "org.other"])) == nil,
                "not Kite",
                &f
            )
            expect(
                (try? BundleRename.plan(source: ["CFBundleExecutable": BundleRename.copyExecutable,
                                                 "CFBundleIdentifier": "com.kite.app"])) == nil,
                "already the copy",
                &f
            )
        },
        .init(name: "renamed copy problems are found before launch") { f in
            let good = [
                "CFBundleIdentifier": BundleRename.copyBundleID,
                "CFBundleExecutable": BundleRename.copyExecutable,
                "CFBundleName": BundleRename.copyExecutable,
                "CFBundleDisplayName": BundleRename.copyExecutable,
            ]
            expect(BundleRename.problems(copy: good, executableExists: true).isEmpty, "good copy", &f)
            expect(BundleRename.problems(copy: good, executableExists: false).count == 1, "missing exe", &f)
            var bad = good
            bad["CFBundleIdentifier"] = BundleRename.userBundleID
            bad["CFBundleName"] = "Kite"
            expect(BundleRename.problems(copy: bad, executableExists: true).count == 2, "id and name", &f)
        },
        .init(name: "deletion only inside the run's /private/tmp work folder") { f in
            expect(PathSafety.mayDelete("/private/tmp/kite-ux1-live-20261115-120000"), "work folder", &f)
            expect(PathSafety.mayDelete("/private/tmp/kite-ux1-live-20261115-120000/fixtures/a"), "inside", &f)
            for path in ["/private/tmp", "/private/tmp/kite-ux1-live-", "/private/tmp/other", "/tmp/kite-ux1-live-1",
                         "/private/tmp/kite-ux1-live-1/../../etc", "/Volumes/data/Documents/kite-ux1-live-1", "/"]
            {
                expect(!PathSafety.mayDelete(path), "must refuse \(path)", &f)
            }
            expect(PathSafety.workFolder(timestamp: "T").hasPrefix("/private/tmp/"), "work under /private/tmp", &f)
        },
        .init(name: "copy data paths are the copy's only") { f in
            expect(
                PathSafety.copyDataPaths(home: "/h", bundleID: BundleRename.userBundleID).isEmpty,
                "never the user's",
                &f
            )
            let paths = PathSafety.copyDataPaths(home: "/h", bundleID: BundleRename.copyBundleID)
            expect(paths.count == 2 && paths.allSatisfy { $0.contains(BundleRename.copyBundleID) }, "\(paths)", &f)
        },
    ]
}
