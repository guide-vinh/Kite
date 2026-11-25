import Foundation

/// Read-back of "Sparkle off" (`CopyUpdaterSettings`): the copy's Info.plist and, when given, its preferences domain
/// (`defaults export <domain> -`). Off means both Sparkle keys are `false` where they are read, and Kite's setting is
/// JSON `false` in the domain. Texts name keys and values, never the feed or the key.
public struct UpdaterOffReading: Sendable, Equatable {
    public let plistLines: [String]
    public let defaultsLines: [String]
    public let isOff: Bool

    /// `defaults == nil`: only the plist is judged (before any launch, the domain is empty).
    public init(plist: [String: Any], defaults: [String: Any]?) {
        let plistPart = Self.sparkle(plist, source: "Info.plist")
        plistLines = plistPart.lines
        guard let defaults else {
            defaultsLines = []
            isOff = plistPart.off
            return
        }
        let domainPart = Self.sparkle(defaults, source: "defaults")
        let kite = (defaults[CopyUpdaterSettings.kiteSettingKey] as? Data).map { String(decoding: $0, as: UTF8.self) }
        let kiteText = kite.map { "json \($0)" } ?? "missing"
        defaultsLines = domainPart.lines + ["defaults \(CopyUpdaterSettings.kiteSettingKey) = \(kiteText)"]
        isOff = plistPart.off && domainPart.off && kite == CopyUpdaterSettings.kiteOffJSON
    }

    /// A `defaults export` plist (XML or binary) as a dictionary; `nil` when unreadable.
    public static func domain(from data: Data) -> [String: Any]? {
        // try?: an unreadable export is reported by the caller ("not off", with its own message).
        (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
    }

    public var summary: String {
        (plistLines + defaultsLines).joined(separator: ", ")
    }

    static let sparkleKeys = [CopyUpdaterSettings.automaticChecksKey, CopyUpdaterSettings.automaticUpdateKey]

    static func sparkle(_ dictionary: [String: Any], source: String) -> (lines: [String], off: Bool) {
        var off = true
        let lines = sparkleKeys.map { key in
            let value = bool(dictionary[key])
            off = off && value == false
            return "\(source) \(key) = \(text(value))"
        }
        return (lines, off)
    }

    static func bool(_ value: Any?) -> Bool? {
        if let bool = value as? Bool {
            return bool
        }
        return (value as? NSNumber)?.boolValue
    }

    static func text(_ value: Bool?) -> String {
        value.map { $0 ? "YES" : "NO" } ?? "missing"
    }
}
