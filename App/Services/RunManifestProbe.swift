import CoreKit
import Foundation

/// Tells whether a file event changed one of the manifests task detection reads (step 47, FR-RUN-10). The watcher's
/// events name folders, not files, so the probe stats the manifest names in the event's folders (root names in the
/// project root, `Package.swift` down to `maxDepth`) and compares them with the stamps taken at the last detection.
/// Reads file attributes only, never contents; runs off the caller's actor.
struct RunManifestProbe: Sendable {
    let names: RunManifestNames

    /// Every manifest's stamp under `root` now: the root names in the root, `nestedName` in the folders down to
    /// `maxDepth` (hidden and skipped folders left out). Keys are paths relative to the root.
    @concurrent
    func baseline(root: URL) async -> [String: RunManifestStamp] {
        var folders = [""]
        var level = [""]
        for _ in 0 ..< names.maxDepth {
            level = level.flatMap { subfolders(of: $0, root: root) }
            folders += level
        }
        return stamps(inFolders: folders, root: root)
    }

    /// Whether `event` may have changed a manifest since `baseline` was taken: a rescan always may; otherwise a folder
    /// of the event at most `maxDepth` below the root whose manifests' stamps differ from the baseline's.
    @concurrent
    func hasChanges(
        _ event: FileChangeEvent, root: URL, baseline: [String: RunManifestStamp]
    ) async -> Bool {
        if event.requiresRescan {
            return true
        }
        let folders = candidateFolders(of: event, root: root)
        let current = stamps(inFolders: folders, root: root)
        return folders.contains { folder in
            Self.entries(of: current, in: folder) != Self.entries(of: baseline, in: folder)
        }
    }

    /// The event's folders that may hold a manifest, relative to `root` (`""` for the root itself); folders outside
    /// the root, deeper than `maxDepth`, hidden or skipped are left out. Pure.
    func candidateFolders(of event: FileChangeEvent, root: URL) -> [String] {
        let rootComponents = root.standardizedFileURL.pathComponents
        return event.directories.compactMap { directory -> String? in
            let components = directory.standardizedFileURL.pathComponents
            guard components.starts(with: rootComponents) else {
                return nil
            }
            let relative = Array(components.dropFirst(rootComponents.count))
            guard relative.count <= names.maxDepth, !relative.contains(where: isSkipped) else {
                return nil
            }
            return relative.joined(separator: "/")
        }
        .sorted()
    }

    // MARK: Private

    private func isSkipped(_ folderName: String) -> Bool {
        folderName.hasPrefix(".") || names.skippedFolderNames.contains(folderName)
    }

    /// The names a folder may hold: the root names in the root, `nestedName` below it.
    private func manifestNames(in folder: String) -> Set<String> {
        folder.isEmpty ? names.rootNames : [names.nestedName]
    }

    private func stamps(inFolders folders: [String], root: URL) -> [String: RunManifestStamp] {
        var stamps: [String: RunManifestStamp] = [:]
        for folder in folders {
            // The names as the folder spells them, so a case-insensitive disk does not answer "makefile" for "Makefile"
            // (the detector reads the folder's own names too). An unlistable folder holds no manifest for it either.
            let url = folder.isEmpty ? root : root.appending(path: folder, directoryHint: .isDirectory)
            let present = (try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) ?? []
            for name in manifestNames(in: folder).intersection(present) {
                let relative = folder.isEmpty ? name : folder + "/" + name
                if let stamp = stamp(of: root.appending(path: relative, directoryHint: .notDirectory)) {
                    stamps[relative] = stamp
                }
            }
        }
        return stamps
    }

    private func stamp(of url: URL) -> RunManifestStamp? {
        // No such file (or unreadable attributes): the manifest is absent for detection too, so `nil` is the answer.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        else {
            return nil
        }
        return RunManifestStamp(
            modified: attributes[.modificationDate] as? Date,
            size: (attributes[.size] as? NSNumber)?.intValue
        )
    }

    private func subfolders(of folder: String, root: URL) -> [String] {
        let url = folder.isEmpty ? root : root.appending(path: folder, directoryHint: .isDirectory)
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        // An unlistable folder has no packages for the detector either: nothing to search in it.
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return entries.compactMap { entry in
            // Unreadable resource values: not a folder to search (the detector skips it too).
            let values = try? entry.resourceValues(forKeys: Set(keys))
            guard values?.isDirectory == true, values?.isSymbolicLink != true, !isSkipped(entry.lastPathComponent)
            else {
                return nil
            }
            return folder.isEmpty ? entry.lastPathComponent : folder + "/" + entry.lastPathComponent
        }
    }

    /// The stamps of the manifests directly in `folder`.
    private static func entries(
        of stamps: [String: RunManifestStamp], in folder: String
    ) -> [String: RunManifestStamp] {
        stamps.filter { key, _ in
            let parent = (key as NSString).deletingLastPathComponent
            return parent == folder
        }
    }
}
