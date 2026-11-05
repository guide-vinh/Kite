/// A group of Search Everywhere rows of one kind (`kind`: files, actions or settings). The All tab shows several, each
/// under its kind's header; the other tabs show one, without a header.
struct SearchEverywhereSection: Identifiable, Equatable, Sendable {
    let kind: SearchEverywhereTab
    let items: [SearchEverywhereItem]

    var id: SearchEverywhereTab {
        kind
    }
}
