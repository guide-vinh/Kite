import Foundation

/// Context windows by model id from Claude Code's `cache/model-catalog/*.json` (`catalog.config.models[].id` and
/// `runtime.max_input_tokens`; step 52). Only those two fields are decoded. An unknown model has no window: nothing is
/// guessed and there is no fallback table.
struct ClaudeModelCatalog: Sendable, Equatable {
    let windows: [String: Int]

    init(windows: [String: Int]) {
        self.windows = windows
    }

    /// The catalog in `data`, or `nil` when it is not the catalog's shape.
    init?(data: Data) {
        // `try?`: a file in another shape is "no catalog" (logged by the reader as malformed).
        guard let file = try? JSONDecoder().decode(CatalogFile.self, from: data) else {
            return nil
        }
        var windows: [String: Int] = [:]
        for model in file.catalog.config.models {
            if let window = model.runtime?.maxInputTokens, window > 0 {
                windows[model.id] = window
            }
        }
        self.windows = windows
    }

    /// The window of `model`: its own entry, else the entry that differs from it only by a date suffix
    /// (`claude-haiku-4-5` and `claude-haiku-4-5-20251001` are one model).
    func window(forModel model: String) -> Int? {
        if let window = windows[model] {
            return window
        }
        return windows.first { id, _ in
            Self.isDated(id, of: model) || Self.isDated(model, of: id)
        }?.value
    }

    private static let dateSeparator = "-"
    /// `YYYYMMDD`: a shorter number is a version (`claude-opus-5` and `claude-opus-5-5` are two models).
    private static let dateSuffixLength = 8

    /// `dated` is `base` + `-` + an eight-digit date.
    private static func isDated(_ dated: String, of base: String) -> Bool {
        let prefix = base + dateSeparator
        guard dated.hasPrefix(prefix) else {
            return false
        }
        let suffix = dated.dropFirst(prefix.count)
        return suffix.count == dateSuffixLength && suffix.allSatisfy(\.isASCIIDigitCharacter)
    }

    private struct CatalogFile: Decodable {
        let catalog: Catalog
    }

    private struct Catalog: Decodable {
        let config: Config
    }

    private struct Config: Decodable {
        let models: [Model]
    }

    private struct Model: Decodable {
        let id: String
        let runtime: Runtime?
    }

    private struct Runtime: Decodable {
        let maxInputTokens: Int?

        enum CodingKeys: String, CodingKey {
            case maxInputTokens = "max_input_tokens"
        }
    }
}

private extension Character {
    var isASCIIDigitCharacter: Bool {
        isASCII && isNumber
    }
}
