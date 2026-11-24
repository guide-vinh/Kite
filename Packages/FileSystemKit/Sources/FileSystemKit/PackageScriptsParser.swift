import CoreKit
import Foundation

/// Finds the `scripts` of a `package.json`, by reading its text only (FR-RUN-01). Pure (`PackageScriptsParserTests`).
///
/// Validity comes from `JSONSerialization`: the file must be a JSON object, and `scripts` (when present) an object.
/// Non-string script values are skipped. Scripts keep their file order (`PackageScriptKeyScanner`); a duplicated key
/// is listed once, at its first place, with the value `JSONSerialization` kept.
public enum PackageScriptsParser {
    /// The manifest's file name at the project root.
    public static let fileName = "package.json"

    /// Lockfiles that pick the manager, in priority order when several are present; none of them means npm.
    public static let lockfiles: [(name: String, manager: PackageManager)] = [
        ("pnpm-lock.yaml", .pnpm), ("yarn.lock", .yarn), ("bun.lock", .bun), ("bun.lockb", .bun),
    ]

    private static let scriptsKey = "scripts"
    private static let runWord = "run"

    /// The manager chosen by the lockfiles among `fileNames` (the names in the manifest's folder).
    public static func manager(forFileNames fileNames: Set<String>) -> PackageManager {
        lockfiles.first { fileNames.contains($0.name) }?.manager ?? .npm
    }

    /// The scripts as tasks in file order, and how many names were skipped because `ShellWord` refuses them.
    /// - Throws: `.invalidPackageJSON(path: sourcePath)` when the text is no JSON object or `scripts` no object.
    public static func tasks(
        in data: Data, manager: PackageManager, sourcePath: String
    ) throws(ProjectTaskError) -> (tasks: [ProjectTask], skippedNames: Int) {
        let scripts = try scriptsObject(in: data, sourcePath: sourcePath)
        var seen: Set<String> = []
        var tasks: [ProjectTask] = []
        var skipped = 0
        for name in orderedNames(scripts: scripts, data: data) where seen.insert(name).inserted {
            guard scripts[name] is String else { continue }
            guard let word = ShellWord.quoted(name) else {
                skipped += 1
                continue
            }
            let line = [manager.executable, runWord, word].joined(separator: " ")
            tasks.append(ProjectTask(kind: .packageScript(manager), name: name, commandLine: line))
        }
        return (tasks, skipped)
    }

    private static func scriptsObject(
        in data: Data, sourcePath: String
    ) throws(ProjectTaskError) -> [String: Any] {
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw .invalidPackageJSON(path: sourcePath)
        }
        guard let root = parsed as? [String: Any] else { throw .invalidPackageJSON(path: sourcePath) }
        guard let value = root[scriptsKey] else { return [:] }
        guard let scripts = value as? [String: Any] else { throw .invalidPackageJSON(path: sourcePath) }
        return scripts
    }

    /// The scanner's file order, then (defensively) any key it missed, alphabetically.
    private static func orderedNames(scripts: [String: Any], data: Data) -> [String] {
        let scanned = PackageScriptKeyScanner.scriptKeys(in: data).filter { scripts[$0] != nil }
        let missed = Set(scripts.keys).subtracting(scanned).sorted()
        return scanned + missed
    }
}
