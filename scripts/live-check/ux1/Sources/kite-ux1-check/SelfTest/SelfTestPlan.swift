import Foundation
import UX1CheckCore

/// Catalog, dry-run plan, arguments, fixture texts.
enum SelfTestPlan {
    static let inputs = RunPlan.Inputs(
        app: "/x/Kite.app",
        goFile: "/repo/build/live-check/UX1.go",
        goFileExists: false,
        evidence: "/repo/build/evidence/UX1-live/T",
        work: "/private/tmp/kite-ux1-live-T"
    )

    static let cases: [SelfTest.Case] = [
        .init(name: "catalog: L1–L16, unique, each with covers, steps and a pass rule") { f in
            let ids = CheckCatalog.all.map(\.id)
            expect(ids == (1 ... 16).map { "L\($0)" }, "\(ids)", &f)
            for spec in CheckCatalog.all {
                expect(!spec.covers.isEmpty && !spec.steps.isEmpty && !spec.pass.isEmpty, "\(spec.id) incomplete", &f)
            }
            expect(
                CheckCatalog.spec("L1")?.needs.contains(CheckCatalog.flickerNeed) == true,
                "L1 flicker is a need",
                &f
            )
        },
        .init(name: "dry run: every check, the go file state, the guards and the cleanup") { f in
            let text = RunPlan.text(inputs)
            for spec in CheckCatalog.all {
                expect(text.contains("  \(spec.id) "), "\(spec.id) missing", &f)
            }
            expect(text.contains("absent: a live run would refuse"), "go file state", &f)
            expect(text.contains(BundleRename.copyBundleID) && text.contains("by PID"), "copy addressing", &f)
            expect(text.contains("defaults delete \(BundleRename.copyBundleID)"), "cleanup", &f)
            expect(!text.contains("defaults write"), "never a defaults write", &f)
        },
        .init(name: "arguments: the three modes, nothing else") { f in
            expect(ToolArguments.parse(["--self-test"]) == .selfTest, "self-test", &f)
            let paths = ToolArguments.Paths(app: "a", goFile: "g", evidence: "e")
            expect(
                ToolArguments.parse(["--dry-run", "--app", "a", "--go", "g", "--evidence", "e"]) == .dryRun(paths),
                "dry",
                &f
            )
            expect(
                ToolArguments.parse(["--live", "--evidence", "e", "--go", "g", "--app", "a"]) == .live(paths),
                "live",
                &f
            )
            expect(ToolArguments.parse(["--live", "--app", "a"]) == nil, "missing paths", &f)
            expect(ToolArguments.parse(["--live", "--app", "--go", "g", "--evidence", "e"]) == nil, "missing value", &f)
            expect(ToolArguments.parse(["--self-test", "--live"]) == nil, "extra", &f)
            expect(ToolArguments.parse([]) == nil, "empty", &f)
        },
        .init(name: "S2 launch argument: JSON data literal for projects.openTarget") { f in
            expect(ToolArguments.settingData(json: "\"newWindow\"") == "<226e657757696e646f7722>", "hex", &f)
            expect(ToolArguments.newWindowSetting.first == "-projects.openTarget", "key", &f)
        },
        .init(name: "TERMS launch argument: the terms pre-accepted as JSON data") { f in
            expect(ToolArguments.termsAccepted == ["-terms.acceptedVersion", "<31303030303030>"], "terms", &f)
        },
        .init(name: "fixture shells: alias only in S1/S2; neutral names; harmless title loop") { f in
            expect(FixturePlan.zshrc(withAlias: true).contains("alias claude="), "alias", &f)
            expect(!FixturePlan.zshrc(withAlias: false).contains("claude"), "no claude in S3", &f)
            let names = [FixturePlan.projectA, FixturePlan.projectB, FixturePlan.large, FixturePlan.switching,
                         FixturePlan.committing, FixturePlan.windowOne, FixturePlan.windowTwo]
            expect(Set(names).count == names.count, "unique names", &f)
            expect(
                !names.contains { a in names.contains { b in a != b && b.contains(a) } },
                "no name inside another",
                &f
            )
            expect(
                FixturePlan.titleLoop.hasPrefix("while :; do printf") && !FixturePlan.titleLoop.contains("rm "),
                "title loop",
                &f
            )
            expect(FixturePlan.gitEnvironment(home: "/h")["GIT_CONFIG_GLOBAL"] == "/dev/null", "no user git config", &f)
        },
        .init(name: "timestamps sort and name the run folders") { f in
            let stamp = PathSafety.timestamp(Date(timeIntervalSince1970: 0))
            expect(stamp.count == 15 && stamp.contains("-"), stamp, &f)
        },
    ]
}
