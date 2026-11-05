import CoreKit
import Foundation

/// A setting value whose encoding always fails, to drive the stores' "value not saved" path.
struct UnencodableSetting: Codable, Sendable, Equatable {
    /// A test-only key holding this type.
    static let key = SettingsKey<UnencodableSetting>(name: "tests.unencodable", defaultValue: UnencodableSetting())

    init() {}

    init(from _: any Decoder) throws {}

    func encode(to _: any Encoder) throws {
        throw EncodingError.invalidValue(
            self, EncodingError.Context(codingPath: [], debugDescription: "UnencodableSetting never encodes")
        )
    }
}
