/// The app-wide appearance the user chose: follow the system, or force light or dark.
///
/// The raw values are the stored settings values; an unknown stored value decodes to the default
/// (`AppSettings.appearance.defaultValue`).
enum AppearancePreference: String, CaseIterable, Codable, Sendable {
    case system
    case light
    case dark
}
