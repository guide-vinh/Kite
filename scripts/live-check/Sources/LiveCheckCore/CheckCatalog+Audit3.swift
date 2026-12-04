import Foundation

extension CheckCatalog {
    /// AUDIT3 (QA audit of the areas the first two audits left, 2026-12-04): one scripted check, matrix in
    /// docs/slp/handoff/work/audit3/MATRIX.md, step files in docs/slp/handoff/work/audit3/steps/.
    static let audit3Checks: [CheckDefinition] = [
        CheckDefinition(id: "A3.script", title: "AUDIT3 scripted walk (step file in A3_SCRIPT)", expected: """
        Every step of the file runs on the copy as a user would (menus, keys, double Shift, AX presses, context \
        menus, relaunches); every expect-… line holds. Screenshots and readouts are judged by the auditor.
        """, timeout: .seconds(900)),
    ]
}
