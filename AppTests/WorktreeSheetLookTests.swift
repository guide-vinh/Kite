import AppKit
import CoreKit
import GitKit
@testable import Kite
import SwiftUI
import Testing

/// G5-C review fixes on the worktree name sheet: the name field's font follows the UI text size like the rest of the
/// sheet (it stayed at the system size at Extra Large), and a name problem shows a warning glyph with a localized
/// accessibility label, so colour never carries the error alone.
@MainActor
struct WorktreeSheetLookTests {
    private static let project = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private func prompt(name: String) -> WorktreeNamePromptViewModel {
        let context = GitWorktreeContext(
            mainWorktree: Self.project, containerFolder: URL(filePath: "/Developer/harbor-worktrees"),
            currentBranch: "main", isSubmodule: false, isBare: false, existingBranches: ["main"],
            existingFolderNames: [], suggestedBranch: "ai-session-1", worktrees: []
        )
        let prompt = WorktreeNamePromptViewModel(
            project: Self.project, context: context,
            issues: {
                GitBranchNameRules.issues(for: $0, existingBranches: $1.existingBranches, existingFolderNames: [])
            },
            add: { _ throws(GitError) in throw GitError.worktreeAddFailed(output: "") },
            finish: { _ in }
        )
        prompt.name = name
        return prompt
    }

    private func host(_ prompt: WorktreeNamePromptViewModel, size: UITextSize) -> NSHostingView<some View> {
        let view = NSHostingView(rootView: WorktreeNameSheet(prompt: prompt, cancel: {})
            .environment(\.palette, Palette(theme: .kiteSky))
            .environment(\.uiScale, size.scale))
        view.frame = NSRect(origin: .zero, size: view.fittingSize)
        view.layoutSubtreeIfNeeded()
        return view
    }

    @Test(arguments: UITextSize.allCases)
    func theNameFieldFollowsTheTextSize(size: UITextSize) throws {
        let view = host(prompt(name: "ai-session-1"), size: size)
        let field = try #require(FirstClickProbe.view(of: NSTextField.self, under: view) { $0.isEditable })
        let expected = size.scale.textSize(TypeRamp.body)
        #expect(abs((field.font?.pointSize ?? 0) - expected) < 0.5, "\(size): \(field.font?.pointSize ?? 0)")
    }

    @Test(arguments: ["en", "vi"])
    func aNameProblemCarriesALabelledWarningGlyph(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let label = WorktreeSheetText.problem(bundle: bundle, locale: Locale(identifier: language))
        #expect(!label.isEmpty && label != "terminal.worktree.sheet.problem")
        let invalid = host(prompt(name: "fix login flow"), size: .medium)
        LayoutElementCollector.enableAccessibility()
        #expect(Self.labels(under: invalid).contains { $0.contains(WorktreeSheetText.problem()) })
        let valid = host(prompt(name: "ai-session-1"), size: .medium)
        #expect(
            !Self.labels(under: valid).contains { $0.contains(WorktreeSheetText.problem()) },
            "no problem, no glyph"
        )
    }

    /// Every accessibility label in the view's tree (subviews and SwiftUI's elements).
    private static func labels(under view: NSView) -> [String] {
        var labels: [String] = []
        var visited: Set<ObjectIdentifier> = []
        collect(view, into: &labels, visited: &visited)
        return labels
    }

    private static func collect(_ object: NSObject, into labels: inout [String], visited: inout Set<ObjectIdentifier>) {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            labels.append(info.label)
            children = info.children
        }
        for case let child as NSObject in children {
            collect(child, into: &labels, visited: &visited)
        }
    }
}
