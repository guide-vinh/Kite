import Foundation

/// The avatar colours the user picked in a tile's Color ▸ menu, by canonical project path
/// (`ProjectAvatarColor.pathKey(of:)`). A project without an entry uses its hash colour ("Automatic").
///
/// Stored as a JSON object of path → colour name (`ProjectAvatarColor.name`). An entry whose name this build does not
/// know is dropped while decoding (that project falls back to its hash colour), so one unknown entry never discards the
/// others.
struct ProjectRailColorOverrides: Sendable, Equatable, Codable {
    private(set) var colors: [String: ProjectAvatarColor]

    init(_ colors: [String: ProjectAvatarColor] = [:]) {
        self.colors = colors
    }

    /// The override of the project at `url`, if any.
    func color(for url: URL) -> ProjectAvatarColor? {
        colors[ProjectAvatarColor.pathKey(of: url)]
    }

    /// Sets the project's override; `nil` (Automatic) removes it.
    mutating func setColor(_ color: ProjectAvatarColor?, for url: URL) {
        colors[ProjectAvatarColor.pathKey(of: url)] = color
    }

    init(from decoder: any Decoder) throws {
        let names = try decoder.singleValueContainer().decode([String: String].self)
        colors = names.compactMapValues(ProjectAvatarColor.init(name:))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(colors.mapValues(\.name))
    }
}
