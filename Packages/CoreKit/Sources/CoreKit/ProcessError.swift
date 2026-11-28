import Foundation

/// Failures of `ProcessRunner.run`. A process that ran and exited non-zero is not an error
/// (see `ProcessResult.status`).
public enum ProcessError: Error, LocaleMessageError, Sendable, Equatable {
    /// `Process.run()` threw; `reason` is the underlying error's localized description.
    case launchFailed(executable: URL, reason: String)
    /// The process did not finish within `timeout` and was terminated.
    case timedOut(executable: URL, timeout: Duration)
    /// The calling task was cancelled and the process was terminated.
    case cancelled(executable: URL)

    public var errorDescription: String? {
        message(bundle: .module, locale: .current)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        message(bundle: CoreKitLanguageBundle.bundle(for: locale), locale: locale)
    }

    private func message(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case let .launchFailed(executable, reason):
            let name = executable.lastPathComponent
            return String(localized: "Could not start “\(name)”: \(reason)", bundle: bundle, locale: locale)
        case let .timedOut(executable, timeout):
            let name = executable.lastPathComponent
            let limit = timeout.formatted(.units(width: .wide).locale(locale))
            return String(
                localized: "“\(name)” did not finish within \(limit) and was stopped.",
                bundle: bundle, locale: locale
            )
        case let .cancelled(executable):
            let name = executable.lastPathComponent
            return String(localized: "“\(name)” was cancelled and stopped.", bundle: bundle, locale: locale)
        }
    }
}
