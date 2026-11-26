import Foundation
import Testing

/// RV-REL item 5 (ADR 2026-11-27, VI uses "thư mục"): no Vietnamese value in any String Catalog says "folder".
/// The test reads the catalogs in `App/` and `Packages/` from source, so a new string cannot slip past it.
struct VietnameseWordingTests {
    /// The repository root, two folders above this test file.
    private static var repositoryRoot: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }

    private static let searchedFolders = ["App", "Packages"]
    private static let forbiddenWord = "folder"
    private static let vietnamese = "vi"

    private func catalogs() throws -> [URL] {
        var found: [URL] = []
        for folder in Self.searchedFolders {
            let root = Self.repositoryRoot.appending(path: folder, directoryHint: .isDirectory)
            let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
            let urls = try #require(files?.allObjects as? [URL])
            found += urls.filter { $0.pathExtension == "xcstrings" && !$0.path.contains("/.build/") }
        }
        return found
    }

    /// Every `stringUnit.value` under a localization, plural and device variations included.
    private func values(in node: Any) -> [String] {
        guard let dictionary = node as? [String: Any] else { return [] }
        var result: [String] = []
        if let unit = dictionary["stringUnit"] as? [String: Any], let value = unit["value"] as? String {
            result.append(value)
        }
        for (key, child) in dictionary where key != "stringUnit" {
            result += values(in: child)
        }
        return result
    }

    private func vietnameseValues(of catalog: URL) throws -> [(key: String, value: String)] {
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: catalog))
        let strings = try #require((object as? [String: Any])?["strings"] as? [String: Any])
        return strings.flatMap { key, entry -> [(key: String, value: String)] in
            let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any]
            guard let vietnamese = localizations?[Self.vietnamese] else { return [] }
            return values(in: vietnamese).map { (key: key, value: $0) }
        }
    }

    @Test func noVietnameseValueSaysFolder() throws {
        let files = try catalogs()
        #expect(files.count > 10, "the guard must really read the catalogs")
        var checked = 0
        for file in files {
            for entry in try vietnameseValues(of: file) {
                checked += 1
                #expect(
                    !entry.value.lowercased().contains(Self.forbiddenWord),
                    "\(file.lastPathComponent) \(entry.key): \(entry.value)"
                )
            }
        }
        #expect(checked > 100, "the guard must really read Vietnamese values")
    }
}
