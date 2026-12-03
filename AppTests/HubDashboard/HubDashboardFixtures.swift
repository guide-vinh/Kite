import Foundation
@testable import Kite

/// Invented hub files for the Coordinator dashboard's tests (HUBV2): neutral project names, no real paths.
enum HubDashboardFixtures {
    static let hub = URL(filePath: "/tmp/kite-tests/Kite Hub", directoryHint: .isDirectory)
    static let home = URL(filePath: "/tmp/kite-tests/home", directoryHint: .isDirectory)

    static let projects = """
    # Projects

    Tối đa project chạy cùng lúc: 2

    | project | session name | path | priority | deadline | notes |
    |---|---|---|---|---|---|
    | lighthouse | lighthouse | ~/code/lighthouse | 1 | | release 2.4 |
    | harbor | harbor-sup | `/tmp/kite-tests/code/harbor` | 2 | | |
    | orchard | | ../orchard | 3 | | |
    | | | | | | |
    | | stray | ~/code/stray | | | |
    """

    static let ledger = """
    # Ledger

    | project | task | status | last report | decisions waiting |
    |---|---|---|---|---|
    | lighthouse | T-21 Release 2.4 | running | 2026-12-03 10:20 gate exit 0 | Push 2.4 to main? |
    | harbor | T-22: Parser port | running | parser 60% | none |
    | orchard | CSV export | queued | | — |
    | tidewater | T-17 Settings migration | done | | |
    | broken row | only two |
    """

    static let status = """
    # lighthouse status

    - **State:** waiting-PO (push needs the user)
    - **Doing:** Release 2.4: gate passed
    - Next: push main
    - Decisions waiting: Push 2.4 to main?
    - Branch: release/2.4
    - Last update: 2026-12-03 10:20
    Some prose line: not a key we read.
    - Direct: none
    """
}
