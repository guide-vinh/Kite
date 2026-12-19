import AppKit
import CoreKit
import Foundation
import os
import ProcessKit
import TerminalKit
import TerminalUI

/// The first parts of `AppEnvironment.init`, in the order the app builds them: the context, the settings, the shell
/// and its services, the terminal, the project picker and the workspace registry. Split from `AppEnvironment.swift`
/// (file and function length); no behaviour change.
extension AppEnvironment {
    /// The loggers, the launch timer and the settings store.
    static func context(bundle: Bundle, processEnvironment: [String: String]) -> AppEnvironmentContext {
        #if DEBUG
            // The live-check copy relaunched by Sparkle keeps the harness's fixture shell (`LiveCheckShellPolicy`).
            let processEnvironment = LiveCheckShellPolicy.environment(
                processEnvironment, bundleID: bundle.bundleIdentifier ?? ""
            )
        #endif
        let appName = Self.appName(from: bundle)
        let subsystem = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let loggerFactory = LoggerFactory(subsystem: subsystem)
        let logger = loggerFactory.logger(for: .app)
        let launchTimer = LaunchTimer(logger: logger)
        let isUnderTest = processEnvironment[LaunchEnvironment.underTestKey] == LaunchEnvironment.enabledValue
        let settingsErrors = SettingsErrorCenter()
        let store = Self.settingsStore(isUnderTest: isUnderTest, logger: logger, errors: settingsErrors)
        return AppEnvironmentContext(
            bundle: bundle, processEnvironment: processEnvironment, appName: appName, subsystem: subsystem,
            loggerFactory: loggerFactory, logger: logger, isUnderTest: isUnderTest, launchTimer: launchTimer,
            settingsErrors: settingsErrors, store: store
        )
    }

    /// The terms, appearance, keymap, updates and terminal font settings.
    static func settingsParts(_ context: AppEnvironmentContext) -> (
        TermsViewModel, AppearanceSettingsViewModel, KeymapSettingsViewModel, UpdatesViewModel,
        TerminalSettingsViewModel
    ) {
        let (store, isUnderTest) = (context.store, context.isUnderTest)
        let terms = Self.terms(store: store, isUnderTest: isUnderTest)
        let appearance = AppearanceSettingsViewModel(
            store: store, appearanceApplier: Self.appearanceApplier(isUnderTest: isUnderTest)
        )
        let keymap = KeymapSettingsViewModel(store: store)
        let updates = Self.updates(
            bundle: context.bundle, isUnderTest: isUnderTest, store: store, logger: context.logger
        )
        let terminal = TerminalSettingsViewModel(
            appearance: appearance, fontLister: FontManagerMonospacedFontLister()
        )
        return (terms, appearance, keymap, updates, terminal)
    }

    /// The process runner, the login-shell environment loader, the workspace services, the agent session readers,
    /// Chat and the project icons.
    static func shellParts(_ context: AppEnvironmentContext) -> AppEnvironmentShell {
        let (bundle, isUnderTest, store) = (context.bundle, context.isUnderTest, context.store)
        let (loggerFactory, logger) = (context.loggerFactory, context.logger)
        let runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        let loader = Self.shellEnvironmentLoader(
            runner: runner, processEnvironment: context.processEnvironment, loggerFactory: loggerFactory,
            shellIntegration: Self.shellIntegrationPreparer(bundle: bundle, isUnderTest: isUnderTest, logger: logger)
        )
        let trust = RepositoryTrustViewModel(store: store)
        var services = Self.workspaceServices(
            isUnderTest: isUnderTest,
            runner: runner, store: store, trust: trust, loggerFactory: loggerFactory, logger: logger
        )
        services.commandHistory = Self.commandHistoryStore(
            bundle: bundle, isUnderTest: isUnderTest, loggerFactory: loggerFactory, logger: logger
        )
        let agentSessions = Self.agentSessionReaders(
            isUnderTest: isUnderTest, loader: loader, store: store, logger: loggerFactory.logger(for: .processKit)
        )
        let (chatViews, chatSettings, chat) = Self.chat(
            locator: agentSessions.locator, facts: agentSessions.facts, store: store, loggerFactory: loggerFactory
        )
        services.chat = chat
        let icons = Self.projectIconStore(store: store)
        services.projectIcons = icons
        return AppEnvironmentShell(
            runner: runner, loader: loader, trust: trust, services: services, facts: agentSessions.facts,
            locator: agentSessions.locator, chatViews: chatViews, chatSettings: chatSettings, icons: icons
        )
    }

    /// The terminal's engine and behaviour settings, secure input, notifications and session provider.
    static func terminalParts(_ context: AppEnvironmentContext) -> AppEnvironmentTerminal {
        let (bundle, store, logger) = (context.bundle, context.store, context.logger)
        let scrollback = TerminalScrollbackLength(lines: store.value(for: AppSettings.terminalScrollbackLines))
        let keyOptions = TerminalKeyOptions(store: store)
        let engine = TerminalEngineSettingsViewModel(store: store, scrollback: scrollback, keyOptions: keyOptions)
        let secureInput = Self.terminalSecureInput(isUnderTest: context.isUnderTest, logger: logger)
        let behavior = TerminalBehaviorSettingsViewModel(store: store)
        behavior.onSecureInputChange = { secureInput.update() }
        let notifications = Self.terminalNotifications(isUnderTest: context.isUnderTest, store: store, logger: logger)
        let linkRouter = TerminalEditorLinkRouter(logger: logger)
        let provider = Self.terminalSessionProvider(
            store: store, loggers: context.loggerFactory, linkRouter: linkRouter,
            live: (scrollback, keyOptions), program: TerminalProgramIdentity(bundle: bundle),
            clipboardName: Self.clipboardName(bundle: bundle)
        )
        return AppEnvironmentTerminal(
            engine: engine, secureInput: secureInput, behavior: behavior, attention: notifications.center,
            notificationSettings: notifications.settings, linkRouter: linkRouter, provider: provider
        )
    }

    /// Settings navigation and what every window's Search Everywhere shares over it.
    static func searchParts() -> (SettingsNavigationViewModel, SearchEverywhereContext) {
        let navigation = SettingsNavigationViewModel()
        return (navigation, Self.searchEverywhereContext(settingsNavigation: navigation))
    }

    /// The project picker (with its recent branches) and the trigger that re-checks its recent folders.
    static func pickerParts(
        _ context: AppEnvironmentContext, shell: AppEnvironmentShell
    ) -> (ProjectPickerViewModel, RecentProjectsAvailabilityTrigger) {
        let branches = Self.recentBranches(loader: shell.loader, services: shell.services, logger: context.logger)
        let picker = Self.projectPicker(
            store: context.store, appName: context.appName, recentBranches: branches,
            restoresOpenProjects: !context.isUnderTest, logger: context.logger, settingsErrors: context.settingsErrors
        )
        let availability = RecentProjectsAvailabilityTrigger(mainMenu: { NSApp.mainMenu }) { [weak picker] in
            await picker?.refreshAvailability()
        }
        return (picker, availability)
    }

    /// The workspace registry, with the update relaunch's resumes and hold and the terminal links wired to it.
    static func registry(
        _ context: AppEnvironmentContext, shell: AppEnvironmentShell, terminal: AppEnvironmentTerminal,
        appearance: AppearanceSettingsViewModel, searchEverywhere: SearchEverywhereContext, updates: UpdatesViewModel
    ) -> WorkspaceRegistry {
        let (bundle, isUnderTest, store, logger) = (context.bundle, context.isUnderTest, context.store, context.logger)
        let openProjects = OpenProjectsLookup()
        let registry = Self.workspaceRegistry(
            store: store, loader: shell.loader, services: shell.services, sessionProvider: terminal.provider,
            appearance: appearance, searchEverywhere: searchEverywhere, logger: logger,
            loggerSubsystem: context.subsystem, settingsErrors: context.settingsErrors, attention: terminal.attention,
            secureInput: terminal.secureInput,
            scrollback: Self.terminalScrollbackStore(bundle: bundle, isUnderTest: isUnderTest, logger: logger),
            openProjects: openProjects, updateResumes: Self.updateRelaunchResumes(store: store, bundle: bundle),
            claudeLaunch: Self.claudeLaunchSettings(
                bundle: bundle, isUnderTest: isUnderTest, runner: shell.runner, store: store,
                logger: context.loggerFactory.logger(for: .processKit)
            )
        )
        openProjects.registry = registry
        Self.recordUpdateResumes(on: updates, registry: registry, store: store, bundle: bundle)
        Self.holdUpdateRelaunch(on: updates, registry: registry, appName: context.appName, logger: logger)
        terminal.linkRouter.lookup = registry
        return registry
    }

    /// Asks before quitting while a window has unsaved changes; before the app goes, writes each Claude tab's Remote
    /// Control with the record (RCRESUME2) and flushes the command history.
    static func terminationGuard(registry: WorkspaceRegistry, services: WorkspaceServices) -> TerminationGuard {
        let flush = flushBeforeQuit(services.commandHistory)
        return TerminationGuard(workspaces: { registry.openWorkspaces }, beforeQuit: {
            await registry.captureAgentLaunchOptions()
            await flush?()
        })
    }

    /// In-memory settings under tests (nothing is persisted), the user's defaults otherwise.
    /// Both report their failures to `errors`.
    private static func settingsStore(
        isUnderTest: Bool, logger: Logger, errors: SettingsErrorCenter
    ) -> any SettingsStore {
        if isUnderTest {
            logger.info("Running under tests with in-memory settings; nothing is persisted")
            return InMemorySettingsStore(logger: logger) { errors.deliver($0) }
        }
        // Composition root: the only place in the app that touches the process-wide defaults database.
        // Everything else receives it through the injected `SettingsStore`.
        return UserDefaultsSettingsStore(defaults: UserDefaults.standard, logger: logger) { errors.deliver($0) }
    }

    /// Sets `NSApp.appearance`, except under tests: the hosted test app keeps the host's appearance (tests set the
    /// appearance of their own windows).
    private static func appearanceApplier(isUnderTest: Bool) -> any AppAppearanceApplying {
        isUnderTest ? InertAppearanceApplier() : AppKitAppearanceApplier()
    }

    /// The real login-shell environment loader. Only the shell path and failure reasons are logged, never values.
    private static func shellEnvironmentLoader(
        runner: FoundationProcessRunner,
        processEnvironment: [String: String],
        loggerFactory: LoggerFactory,
        shellIntegration: ShellIntegrationPreparer?
    ) -> ShellEnvironmentLoader {
        ShellEnvironmentLoader(provider: LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(
                environment: processEnvironment,
                accountShellPath: LoginShellResolver.accountShellPath
            ),
            inheritedEnvironment: processEnvironment,
            systemValues: .live(),
            logger: loggerFactory.logger(for: .processKit)
        ), shellIntegrationPreparer: shellIntegration)
    }
}
