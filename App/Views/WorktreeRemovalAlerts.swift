import SwiftUI

/// Remove Worktree…'s alerts in the window of the project it was chosen in (G5): the refusal of the main or a locked
/// worktree (OK only), the clean confirmation, the refusal with "Remove Anyway…", and the second dialog that names what
/// is lost. Cancel is the default button (Return) and Esc cancels; only the destructive buttons remove. Each alert sits
/// on its own view, so the second one can follow the first.
struct WorktreeRemovalAlerts: View {
    let removal: WorktreeRemovalViewModel
    let project: URL
    @Environment(\.locale) private var locale

    var body: some View {
        ZStack {
            Color.clear
                .alert(title, isPresented: binding(for: .info), presenting: shown) { _ in
                    Button(role: .cancel, action: removal.cancel) {
                        Text(verbatim: WorktreeRemovalText.okay(bundle: bundle, locale: locale))
                    }
                } message: { prompt in
                    Text(verbatim: WorktreeRemovalText.message(prompt.step, bundle: bundle, locale: locale))
                }
            Color.clear
                .alert(title, isPresented: binding(for: .refusal), presenting: shown) { prompt in
                    cancelButton
                    Button {
                        removal.removeAnyway(prompt)
                    } label: {
                        Text(verbatim: WorktreeRemovalText.removeAnyway(bundle: bundle, locale: locale))
                    }
                } message: { prompt in
                    Text(verbatim: WorktreeRemovalText.message(prompt.step, bundle: bundle, locale: locale))
                }
            Color.clear
                .alert(title, isPresented: binding(for: .confirmation), presenting: shown) { prompt in
                    Button(role: .destructive) {
                        Task { await removal.confirm(prompt) }
                    } label: {
                        Text(verbatim: WorktreeRemovalText.destructiveButton(
                            prompt.step, bundle: bundle, locale: locale
                        ))
                    }
                    cancelButton
                } message: { prompt in
                    Text(verbatim: WorktreeRemovalText.message(prompt.step, bundle: bundle, locale: locale))
                }
        }
        .accessibilityHidden(true)
    }

    /// Which of the three alerts a step uses.
    private enum Form {
        case info
        case refusal
        case confirmation

        init(_ step: WorktreeRemovalStep) {
            switch step {
            case .refusedMain, .refusedLocked: self = .info
            case .refused: self = .refusal
            case .confirm, .confirmLoss: self = .confirmation
            }
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    /// The prompt shown in this window, if any.
    private var shown: WorktreeRemovalPrompt? {
        guard let prompt = removal.prompt, prompt.origin == project else {
            return nil
        }
        return prompt
    }

    private var title: Text {
        Text(verbatim: shown.map { WorktreeRemovalText.title($0.step, bundle: bundle, locale: locale) } ?? "")
    }

    private var cancelButton: some View {
        Button(role: .cancel, action: removal.cancel) {
            Text(verbatim: WorktreeRemovalText.cancel(bundle: bundle, locale: locale))
        }
        .keyboardShortcut(.defaultAction)
    }

    /// Shown while this window's prompt uses `form`. A dismissal cancels unless a button already moved the prompt on
    /// (Remove Anyway…); the buttons get the presented prompt, so the order of the two does not matter.
    private func binding(for form: Form) -> Binding<Bool> {
        Binding(
            get: { shown.map { Form($0.step) == form } ?? false },
            set: { isShown in
                if !isShown, let shown, Form(shown.step) == form {
                    removal.cancel()
                }
            }
        )
    }
}
