#if DEBUG
import Foundation
import os

extension AppEnvironment {
    /// The live-check hook (LIVEFREE), started only in the harness's renamed copy launched with its argument
    /// (`LiveCheckHookPolicy`); Debug builds only.
    static func liveCheckHook(
        bundle: Bundle, keymap: KeymapSettingsViewModel, registry: WorkspaceRegistry, logger: Logger
    ) -> LiveCheckHook? {
        LiveCheckHook.installIfRequested(
            bundle: bundle, arguments: ProcessInfo.processInfo.arguments,
            keyActions: LiveCheckKeyActions(keymap: { keymap.keymap }, workspaces: { registry.openWorkspaces }),
            logger: logger
        )
    }
}
#endif
