import LiveCheckCore

/// Maps catalog ids to implementations. Each group lives in its own file under `Checks/` so Peers can work in
/// parallel without touching the same file. A catalog id without an implementation yields
/// `CheckOutcome.noImplementation` ("no implementation yet"): that text stays honest until a Peer fills it.
@MainActor
struct CheckRegistry {
    private let implementations: [String: any Check]
    let duplicates: [String]
    let unknown: [String]

    init(catalog: CheckCatalog) {
        let all = V1Group.checks() + TerminalGroup.checks() + EditorGroup.checks() + T43Group.checks()
            + L2AIGroup.checks() + L2TermGroup.checks() + TermTabGroup.checks()
            + DragTabsGroup.checks() + AuditGroup.checks() + LiveFreeGroup.checks() + UpdateRelaunchGroup.checks()
            + AuditBasicGroup.checks() + IdleWindowGroup.checks() + SplitGroup.checks()
            + [Audit3ScriptCheck()]
        var map: [String: any Check] = [:]
        var duplicates: [String] = []
        for check in all {
            if map[check.id] != nil {
                duplicates.append(check.id)
            }
            map[check.id] = check
        }
        let known = Set(catalog.ids)
        implementations = map
        self.duplicates = duplicates
        unknown = map.keys.filter { !known.contains($0) }.sorted()
    }

    func implementation(for id: String) -> (any Check)? {
        implementations[id]
    }

    var implementedIDs: [String] {
        implementations.keys.sorted()
    }
}
