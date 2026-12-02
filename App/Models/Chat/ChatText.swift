import Foundation

/// The Chat view's row texts (CHATVIEW), from the `Chat` table.
enum ChatText {
    /// The list's accessibility label.
    static func listLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.list.label", defaultValue: "Chat", table: "Chat", bundle: bundle, locale: locale)
    }

    static func copyCode(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.code.copy", defaultValue: "Copy", table: "Chat", bundle: bundle, locale: locale)
    }

    static func thought(characters: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard characters > 0 else {
            return String(
                localized: "chat.thought",
                defaultValue: "Thought",
                table: "Chat",
                bundle: bundle,
                locale: locale
            )
        }
        let count = characters.formatted(.number.locale(locale))
        return String(
            localized: "chat.thought.characters", defaultValue: "Thought · \(count) characters",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func running(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.tool.running", defaultValue: "Running…", table: "Chat", bundle: bundle, locale: locale)
    }

    static func failed(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.tool.error", defaultValue: "Error", table: "Chat", bundle: bundle, locale: locale)
    }

    static func interrupted(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.tool.interrupted", defaultValue: "Interrupted", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    /// "image · 38 KB", "3 images · 1.2 MB".
    static func images(_ count: Int, bytes: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let size = Int64(bytes).formatted(.byteCount(style: .file).locale(locale))
        guard count > 1 else {
            return String(
                localized: "chat.tool.image", defaultValue: "image · \(size)", table: "Chat", bundle: bundle,
                locale: locale
            )
        }
        return String(
            localized: "chat.tool.images", defaultValue: "\(count) images · \(size)",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func input(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.tool.input", defaultValue: "Input", table: "Chat", bundle: bundle, locale: locale)
    }

    static func result(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.tool.result", defaultValue: "Result", table: "Chat", bundle: bundle, locale: locale)
    }

    static func showAll(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.tool.showAll", defaultValue: "Show All", table: "Chat", bundle: bundle, locale: locale)
    }

    static func loading(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.loading", defaultValue: "Loading…", table: "Chat", bundle: bundle, locale: locale)
    }

    static func unavailable(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.content.unavailable", defaultValue: "Not available: the conversation's file changed.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    /// Under a capped text: "First 12 lines shown".
    static func firstLines(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.cap.lines", defaultValue: "First \(count) lines shown",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func firstCharacters(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let shown = count.formatted(.number.locale(locale))
        return String(
            localized: "chat.cap.characters", defaultValue: "First \(shown) characters shown",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func compacted(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.compacted", defaultValue: "Conversation compacted", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func interruptedByUser(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.note.interrupted", defaultValue: "Interrupted by you", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    /// "Worked for 1m 12s".
    static func worked(milliseconds: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let duration = Duration.milliseconds(milliseconds)
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .narrow).locale(locale))
        return String(
            localized: "chat.note.worked", defaultValue: "Worked for \(duration)",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func apiError(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "chat.apiError", defaultValue: "API error", table: "Chat", bundle: bundle, locale: locale)
    }

    static func unsupported(_ type: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.unsupported", defaultValue: "Kite can't show this item yet (\(type))",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func imageUnavailable(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.image.unavailable", defaultValue: "Image not available", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    /// The viewer header's name of a transcript image: "Image 2".
    static func image(number: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.image.name", defaultValue: "Image \(number)", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func openImage(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.image.open", defaultValue: "Open in Image Viewer", table: "Chat", bundle: bundle,
            locale: locale
        )
    }

    static func promptCut(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.prompt.cut", defaultValue: "The rest of this prompt is in the terminal.",
            table: "Chat", bundle: bundle, locale: locale
        )
    }

    static func newMessages(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "chat.newMessages", defaultValue: "New Messages", table: "Chat", bundle: bundle, locale: locale
        )
    }

    /// The live footer: "Working · Bash", or "Working".
    static func working(tool: String?, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let tool else {
            return String(
                localized: "chat.working",
                defaultValue: "Working",
                table: "Chat",
                bundle: bundle,
                locale: locale
            )
        }
        return String(
            localized: "chat.working.tool", defaultValue: "Working · \(tool)",
            table: "Chat", bundle: bundle, locale: locale
        )
    }
}
