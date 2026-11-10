import Foundation

/// The question before a Markdown link leaves Kite: "Open example.org in your browser?" for `http`/`https`, "Write
/// to someone@example.org in your mail app?" for `mailto`. The message is the full link, so nothing is hidden.
struct ExternalLinkPrompt: Equatable, Sendable, Identifiable {
    let url: URL

    var id: URL {
        url
    }

    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        if url.scheme?.lowercased() == MarkdownLinkRouter.mailScheme {
            let address = url.path(percentEncoded: false)
            return String(
                localized: "preview.link.mailTitle", defaultValue: "Write to \(address) in your mail app?",
                table: "Preview", bundle: bundle, locale: locale
            )
        }
        let host = url.host(percentEncoded: false) ?? url.absoluteString
        return String(
            localized: "preview.link.webTitle", defaultValue: "Open \(host) in your browser?",
            table: "Preview", bundle: bundle, locale: locale
        )
    }

    var message: String {
        url.absoluteString
    }
}
