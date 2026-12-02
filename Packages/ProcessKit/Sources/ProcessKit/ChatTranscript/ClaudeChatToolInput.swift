/// A `tool_use` block's input, its string values only (for the one-line summary). Other values are not kept.
struct ClaudeChatToolInput: Decodable, Sendable, Equatable {
    let strings: [String: String]

    init(strings: [String: String] = [:]) {
        self.strings = strings
    }

    private struct AnyKey: CodingKey {
        let stringValue: String
        let intValue: Int? = nil

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue _: Int) {
            nil
        }
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: AnyKey.self)
        var strings: [String: String] = [:]
        for key in container.allKeys {
            if let value = container.lenient(String.self, forKey: key) {
                strings[key.stringValue] = value
            }
        }
        self.strings = strings
    }
}
