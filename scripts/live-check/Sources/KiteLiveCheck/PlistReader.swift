import Foundation
import LiveCheckCore

/// Reads an app's Info.plist as a dictionary (`nil` when missing or unreadable).
enum PlistReader {
    static func dictionary(at url: URL) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: url.path) else { return nil }
        let object: Any
        do {
            object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        } catch {
            return nil
        }
        return object as? [String: Any]
    }

    static func bundleID(at url: URL) -> String? {
        dictionary(at: url)?[InfoPlistRename.identifierKey] as? String
    }
}
