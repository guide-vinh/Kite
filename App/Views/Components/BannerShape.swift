/// How a banner sits in its container.
enum BannerShape: Sendable, Equatable {
    /// Full-width bar; when the style has a border it is a bottom hairline (error banner, notices).
    case bar
    /// Rounded and inset from the container edges; the border runs all around (merge/rebase banner).
    case inset
}
