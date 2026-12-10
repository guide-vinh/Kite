import CoreKit
import Foundation

/// Why the coordinator hub's template could not be written (`HubTemplateWriting`, step 52).
enum HubTemplateError: Error, LocaleMessageError, Equatable {
    /// The app bundle lacks the template file `name` (a broken install).
    case resourceMissing(name: String)
    /// Writing `path` (or making its folder) failed.
    case writeFailed(path: String)
    /// No default hub folder (S53): the system has no Documents folder, or every `Kite Hub` name is a project.
    case noDefaultFolder

    var errorDescription: String? {
        message(bundle: .main, locale: .current)
    }

    /// The message in `locale`'s language (the banner's `\.locale`).
    func message(locale: Locale) -> String {
        message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .resourceMissing(name):
            String(
                localized: "error.coordinator.resourceMissing",
                defaultValue: "Kite could not find its coordinator template file “\(name)”.",
                bundle: bundle, locale: locale
            )
        case .noDefaultFolder:
            String(
                localized: "error.coordinator.noDefaultFolder",
                defaultValue: """
                Kite could not find a free “\(CoordinatorHub.defaultFolderName)” folder in Documents. Choose the hub \
                folder in Settings → General.
                """,
                bundle: bundle, locale: locale
            )
        case let .writeFailed(path):
            String(
                localized: "error.coordinator.writeFailed",
                defaultValue: "Kite could not write “\((path as NSString).abbreviatingWithTildeInPath)”.",
                bundle: bundle, locale: locale
            )
        }
    }
}
