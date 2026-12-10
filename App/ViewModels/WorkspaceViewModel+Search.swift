import CoreKit
import Foundation

/// Quick Open, Search Everywhere and Find in Files in a workspace: the index lifecycle, the searcher choice, the cards
/// and the popup, and the open / reveal actions of the results.
extension WorkspaceViewModel {
    /// The index's options: the tree's toggles, so what the tree can show is what Quick Open can find.
    var indexOptions: FileIndexOptions {
        FileIndexOptions(includeHidden: tree.showHiddenFiles, respectsGitignore: tree.respectGitignore)
    }

    /// The Find in Files searcher: `git grep` when the project is inside a git repository (as the git panel last
    /// reported), else the folder walk.
    var contentSearcher: any ContentSearching {
        if repositoryRoot != nil, let gitServices {
            return gitServices.contentSearch
        }
        return services.search.folderSearch
    }

    /// Search Everywhere on `tab` (double-⇧: All; Go to File: Files; Find Action: Actions); closes Go to Line,
    /// Recent Files and the Find in Files popup.
    func showSearchEverywhere(_ tab: SearchEverywhereTab) {
        guard !branchPopup.isRunning else { return }
        changes.cancelDiscard()
        commit.cancelAmend()
        branchPopup.yieldToOtherCard()
        dismissProjectSwitcher?()
        commandHistory.dismiss()
        goToLine.dismiss()
        findPopup.dismiss()
        searchEverywhere.present(tab)
    }

    /// ⇧⌘F, ⌘3 (View > Tool Windows > Search) and Search Everywhere's "Find in Files: …" row: opens the Find in Files
    /// popup with its query field focused (focused again when it is already open), keeping the last query, options
    /// and globs unless `query` gives a new text. Closes Search Everywhere, Recent Files and Go to Line.
    func showFindInFiles(query: String? = nil) {
        guard !branchPopup.isRunning else { return }
        changes.cancelDiscard()
        commit.cancelAmend()
        branchPopup.yieldToOtherCard()
        dismissProjectSwitcher?()
        commandHistory.dismiss()
        goToLine.dismiss()
        searchEverywhere.dismiss()
        quickOpen.dismiss()
        findPopup.present(query: query)
    }

    /// View > Tool Windows > Search (⌘3): the Find in Files popup, after restoring a maximized terminal's layout (a
    /// tool window key, brief 42 A item 9). Edit > Find in Files… (⇧⌘F) keeps the layout: the popup is centred over
    /// the window and opening a result restores it (`select(_:)`).
    func showSearchToolWindow() {
        guard !branchPopup.isRunning else { return }
        toolWindows.restoreLayout(restoringFocus: false)
        showFindInFiles()
    }

    /// ⌃⇧`, Git > Branches… and the branch button: toggles the branch popup, closing the other cards. While git runs it
    /// does nothing, as every other opener: only Esc or Cancel stops git.
    func toggleBranches() {
        guard !branchPopup.isRunning else { return }
        toolWindows.restoreLayout(restoringFocus: false) // Anchored under the sidebar's branch button.
        changes.cancelDiscard()
        commit.cancelAmend()
        dismissProjectSwitcher?()
        commandHistory.dismiss()
        goToLine.dismiss()
        searchEverywhere.dismiss()
        quickOpen.dismiss()
        findPopup.dismiss()
        branchPopup.toggle()
    }

    /// How the popup's preview sets code: the editor's font and size from Settings and its tab width.
    var findPreviewStyle: FindPreviewTextStyle {
        FindPreviewTextStyle(
            fontName: terminal.appearance.terminalFontName,
            fontSize: terminal.appearance.editorFontSize,
            tabWidth: services.settings.value(for: AppSettings.editorTabWidth)
        )
    }

    /// Called after the tree's first listing (`start()`): installs the index once git is known (its `ls-files`
    /// enumerator, or none without git) and rebuilds it with the tree's toggles in a `.utility` task. Runs once per
    /// workspace in a project window (`startForLifetime()`); a view hosted on its own rebuilds on each `start()`.
    func startIndexing() async {
        if !fileIndex.isInstalled {
            let gitEnumerator = await resolveGitServices()?.fileEnumerator
            fileIndex.install(services.search.makeFileIndex(gitEnumerator))
        }
        fileIndex.rebuild(options: indexOptions)
    }

    /// The project's Quick Open index, Quick Open and Find in Files (built once, in `init`).
    static func makeSearch(
        project: Project,
        services: WorkspaceServices,
        errors: WorkspaceErrorReporter
    ) -> (ProjectIndexController, QuickOpenViewModel, FindInFilesViewModel) {
        let fileIndex = ProjectIndexController(root: project.url, errors: errors, logger: services.logger)
        let findInFiles = FindInFilesViewModel(
            projectRoot: project.url, errors: errors, logger: services.logger,
            resultLimit: services.search.findResultLimit
        )
        return (fileIndex, QuickOpenViewModel(projectRoot: project.url, index: fileIndex), findInFiles)
    }

    /// The Find in Files popup over `find`, previewing through the editor's text file service (built once, in
    /// `init`).
    static func makeFindPopup(
        find: FindInFilesViewModel,
        project: Project,
        services: WorkspaceServices
    ) -> FindInFilesPopupViewModel {
        let preview = FindPreviewViewModel(
            projectRoot: project.url,
            service: services.textFiles,
            logger: services.logger
        )
        return FindInFilesPopupViewModel(find: find, preview: preview)
    }

    /// Wires Quick Open and Find in Files to the workspace (called once from `init`).
    func connectSearch() {
        fileIndex.onChange = { [weak self] in
            self?.quickOpen.indexChanged()
        }
        tree.onOptionsChange = { [weak self] in
            self?.searchScopeChanged()
        }
        quickOpen.openTabFiles = { [weak self] in
            self?.editorTabs.recentFiles ?? []
        }
        quickOpen.onOpenFile = { [weak self] url in
            self?.openSearchResult(url)
        }
        quickOpen.onRevealFolder = { [weak self] url in
            guard let self else { return }
            Task {
                await self.revealInTree(url)
            }
        }
        searchEverywhere.onOpenFileAtLine = { [weak self] url, target in
            self?.openSearchResult(url, at: target)
        }
        searchEverywhere.onFindInFiles = { [weak self] query in
            self?.showFindInFiles(query: query)
        }
        findInFiles.searcher = { [weak self] in
            self?.contentSearcher
        }
        findInFiles.scope = { [weak self] in
            self?.indexOptions ?? FileIndexOptions()
        }
        findInFiles.onOpen = { [weak self] url, line, column, length in
            self?.open(url: url, line: line, column: column, length: length)
        }
    }

    /// A Quick Open or Search Everywhere file row (AUDIT3 SE-focus): opens `url` like a tree click (at `target` when
    /// the query named a line), then gives the opened file's editor the keyboard. The card's own focus restore runs
    /// first (synchronously, in `dismiss()`), so without this the view that had the keyboard before the card (often a
    /// terminal) kept it and ⌘F / typed keys went there. Returns the task (awaited by tests).
    @discardableResult
    func openSearchResult(_ url: URL, at target: LineColumnQuery? = nil) -> Task<Void, Never> {
        let opening = target.map { open(url: url, line: $0.line, column: $0.column) } ?? select(url)
        return Task { [weak self] in
            await opening.value
            guard let self, editorTabs.activeTab?.isShowing(url) == true else {
                return // A newer selection took the main area: its view keeps the keyboard.
            }
            editorTabs.focusActiveEditor()
        }
    }

    /// A tree toggle changed: the index is rebuilt with the new options and a shown search runs again.
    private func searchScopeChanged() {
        if fileIndex.isInstalled {
            fileIndex.rebuild(options: indexOptions)
        }
        findInFiles.scopeChanged()
    }
}
