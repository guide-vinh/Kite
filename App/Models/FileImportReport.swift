import CoreKit
import Foundation

/// How a drop on the file tree ended, when the tree alone does not say it: items that could not be copied, a drop
/// stopped half way, or copies the tree's options hide. Shown in the window's banner.
struct FileImportReport: Error, LocaleMessageError, Equatable {
    /// Items of the drop.
    let total: Int
    let copied: Int
    /// The first item that failed, if any.
    let failure: FileSystemError?
    /// The names of the copies without a row, and the options that hide them.
    let hiddenNames: [String]
    let hidingRules: Set<TreeHidingRule>

    /// `nil` when there is nothing to say: every item was copied and shows, or the user cancelled before the first.
    init?(
        total: Int,
        copied: Int,
        failure: FileSystemError?,
        hiddenNames: [String] = [],
        hidingRules: Set<TreeHidingRule> = []
    ) {
        guard failure != nil || (copied > 0 && copied < total) || !hiddenNames.isEmpty else { return nil }
        self.total = total
        self.copied = copied
        self.failure = failure
        self.hiddenNames = hiddenNames
        self.hidingRules = hidingRules
    }

    /// Everything the user asked for was done; the banner is a notice, not an error.
    var isNotice: Bool {
        failure == nil
    }

    var errorDescription: String? {
        message(locale: .current)
    }

    func message(locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        var sentences: [String] = []
        if copied < total, total > 1 {
            sentences.append(String(
                localized: "import.report.partial \(copied) \(total)", table: "Workspace", bundle: bundle,
                locale: locale
            ))
        }
        if let failure {
            sentences.append(failure.message(locale: locale))
        }
        if let name = hiddenNames.first {
            sentences.append(hiddenText(name, bundle: bundle, locale: locale))
            sentences.append(remedyText(bundle: bundle, locale: locale))
        }
        return sentences.joined(separator: " ")
    }

    private func hiddenText(_ name: String, bundle: Bundle, locale: Locale) -> String {
        let others = hiddenNames.count - 1
        if others > 0 {
            return String(
                localized: "import.report.hiddenSeveral \(name) \(others)", table: "Workspace", bundle: bundle,
                locale: locale
            )
        }
        return String(localized: "import.report.hidden \(name)", table: "Workspace", bundle: bundle, locale: locale)
    }

    private func remedyText(bundle: Bundle, locale: Locale) -> String {
        if hidingRules == [.hiddenFiles, .gitignore] {
            return String(localized: "import.report.remedy.both", table: "Workspace", bundle: bundle, locale: locale)
        }
        if hidingRules == [.hiddenFiles] {
            return String(localized: "import.report.remedy.hidden", table: "Workspace", bundle: bundle, locale: locale)
        }
        return String(localized: "import.report.remedy.gitignore", table: "Workspace", bundle: bundle, locale: locale)
    }
}
