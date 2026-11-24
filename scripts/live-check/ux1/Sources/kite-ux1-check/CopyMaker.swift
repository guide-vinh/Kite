import Foundation
import UX1CheckCore

/// Makes the renamed, ad hoc signed copy of the given Kite.app inside the run's /private/tmp work folder.
enum CopyMaker {
    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    static func make(source: URL, work: URL) throws(Failure) -> URL {
        let copy = work.appendingPathComponent("\(BundleRename.copyExecutable).app")
        guard PathSafety.mayDelete(copy.path)
        else { throw Failure(description: "copy path \(copy.path) is not under the work folder") }
        let ditto = Shell.run("/usr/bin/ditto", [source.path, copy.path])
        guard ditto.status == 0 else { throw Failure(description: "ditto failed: \(ditto.output)") }
        let plist = copy.appendingPathComponent("Contents/Info.plist")
        let plan: BundleRename.Plan
        do {
            plan = try BundleRename.plan(source: stringValues(plist))
        } catch {
            throw Failure(description: error.description)
        }
        for (key, value) in plan.values {
            // Set fails when the key is missing (CFBundleDisplayName often is), then Add creates it.
            if Shell.run("/usr/libexec/PlistBuddy", ["-c", "Set :\(key) \(value)", plist.path]).status != 0 {
                Shell.run("/usr/libexec/PlistBuddy", ["-c", "Add :\(key) string \(value)", plist.path])
            }
        }
        let macOS = copy.appendingPathComponent("Contents/MacOS")
        do {
            try FileManager.default.moveItem(
                at: macOS.appendingPathComponent(plan.oldExecutable),
                to: macOS.appendingPathComponent(BundleRename.copyExecutable)
            )
        } catch {
            throw Failure(description: "could not rename the executable: \(error.localizedDescription)")
        }
        let sign = Shell.run("/usr/bin/codesign", ["-f", "--deep", "-s", "-", copy.path])
        guard sign.status == 0 else { throw Failure(description: "ad hoc signing failed: \(sign.output)") }
        let problems = BundleRename.problems(
            copy: stringValues(plist),
            executableExists: FileManager.default.fileExists(
                atPath: macOS.appendingPathComponent(BundleRename.copyExecutable).path
            )
        )
        guard problems.isEmpty
        else { throw Failure(description: "copy not renamed: " + problems.joined(separator: "; ")) }
        return copy
    }

    static func stringValues(_ plist: URL) -> [String: String] {
        guard let dictionary = NSDictionary(contentsOf: plist) else { return [:] }
        var values: [String: String] = [:]
        for case let (key as String, value as String) in dictionary {
            values[key] = value
        }
        return values
    }
}
