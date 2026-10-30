# Kite — developer commands (see CLAUDE.md §10).
SHELL := /bin/bash
# Package versions are locked: the only lockfile is Packages/TerminalKit/Package.resolved
# (the only kit with remote dependencies). Every build/test checks Xcode's checkout against it
# (`verify-pins`). Updating dependencies is an explicit step (`make resolve`), never a side effect.

PROJECT        := Kite.xcodeproj
SCHEME         := Kite
CONFIGURATION  := Debug
BUILD_DIR      := build
DERIVED_DATA   := $(BUILD_DIR)/DerivedData
SOURCE_PKGS    := $(BUILD_DIR)/SourcePackages
LOCKFILE       := Packages/TerminalKit/Package.resolved
WORKSPACE_STATE := $(SOURCE_PKGS)/workspace-state.json
PACKAGES       := CoreKit ProcessKit GitKit FileSystemKit TerminalKit EditorKit
APP_PRODUCT    := $(DERIVED_DATA)/Build/Products/$(CONFIGURATION)/Kite.app
LOG_DIR        := $(BUILD_DIR)/logs
CHECK_WARNINGS := scripts/check-warnings.sh
ALLOWED_WARNINGS := scripts/allowed-warnings.txt
# Runs a command, tees its output to a log and exits with the command's status (make 3.81 ignores
# .SHELLFLAGS, so a plain `cmd | tee log` recipe would always succeed).
RUN_LOGGED     := scripts/run-logged.sh

# SwiftTerm commit pinned in Packages/TerminalKit/Package.swift and the release it belongs to (`make audit`).
SWIFTTERM_REPO    := https://github.com/migueldeicaza/SwiftTerm.git
SWIFTTERM_REV     := 464df5207fc2432e16c9a23abe538187196daf5f
SWIFTTERM_VERSION := 1.19.0
OSV_QUERY_URL     := https://api.osv.dev/v1/query

XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(CONFIGURATION) \
	-destination 'platform=macOS' -derivedDataPath $(DERIVED_DATA) \
	-clonedSourcePackagesDirPath $(SOURCE_PKGS) \
	-disableAutomaticPackageResolution -skipPackagePluginValidation

.PHONY: generate themes hooks resolve verify-pins build test test-gates perf perf-fs perf-editor perf-search perf-search-debug perf-launch run lint audit clean

generate: hooks
	xcodegen generate --quiet

# Regenerates the theme colorsets in App/Resources/Assets.xcassets from docs/design/themes/themes.json
# (ADR 0024). Not part of `make build`: run it after editing themes.json and commit the output.
themes:
	python3 -I scripts/generate-theme-assets.py

# Conventional Commits check on every commit (scripts/git-hooks/commit-msg).
hooks:
	git config core.hooksPath scripts/git-hooks

# Explicit dependency update: rewrites the committed lockfile. Review its diff before committing.
resolve:
	swift package --package-path Packages/TerminalKit update

verify-pins:
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -clonedSourcePackagesDirPath $(SOURCE_PKGS) \
		-resolvePackageDependencies -skipPackagePluginValidation -quiet
	python3 -I scripts/verify-pins.py $(WORKSPACE_STATE) $(LOCKFILE)

# Zero-warning gate: any "warning:" line outside scripts/allowed-warnings.txt fails the target.
build: verify-pins
	$(RUN_LOGGED) $(LOG_DIR)/build.log -- $(XCODEBUILD) build
	$(CHECK_WARNINGS) $(LOG_DIR)/build.log $(ALLOWED_WARNINGS)

test: verify-pins
	@for pkg in $(PACKAGES); do \
		echo "==> swift test $$pkg"; \
		$(RUN_LOGGED) $(LOG_DIR)/test-$$pkg.log -- \
			swift test --package-path Packages/$$pkg --only-use-versions-from-resolved-file || exit 1; \
		$(CHECK_WARNINGS) $(LOG_DIR)/test-$$pkg.log $(ALLOWED_WARNINGS) || exit 1; \
	done
	$(RUN_LOGGED) $(LOG_DIR)/test-app.log -- $(XCODEBUILD) test
	$(CHECK_WARNINGS) $(LOG_DIR)/test-app.log $(ALLOWED_WARNINGS)

# Slow self-test of the gate mechanism (on demand; not part of `make test`).
test-gates:
	scripts/test-make-gates.sh

# Opt-in performance check (not part of `make test`): lists a 50k-entry folder (CLAUDE.md §7).
perf:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-listing.log -- \
		swift test --package-path Packages/FileSystemKit --filter listsFiftyThousandEntries
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-listing.log $(ALLOWED_WARNINGS)

# Opt-in editor performance check (not part of `make test`): open a 1 MB file < 200 ms, typing in 10k lines.
perf-editor:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-editor.log -- \
		swift test --package-path Packages/EditorKit --filter EditorPerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-editor.log $(ALLOWED_WARNINGS)

# Opt-in Quick Open performance check (not part of `make test`): a generated nested 50k-file project; index build +
# first results (3 runs); per query, typed keystrokes and cold (pasted) searches, 3 runs each (min/median/max),
# failing over a 50 ms median. Built optimized (`-c release`, like the shipped app; `-enable-testing` because other
# test files use `@testable`). Numbers in docs/slp/reports/19-search.md.
perf-search:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-search.log -- \
		swift test -c release -Xswiftc -enable-testing --package-path Packages/FileSystemKit \
		--filter SearchPerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-search.log $(ALLOWED_WARNINGS)

# The same Quick Open check in the Debug build the app is run with (`make build`/`make run`): the typed keystroke
# median must stay under 50 ms there too; cold (pasted) searches are reported, asserted only by `perf-search`.
perf-search-debug:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-search-debug.log -- \
		swift test --package-path Packages/FileSystemKit --filter SearchPerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-search-debug.log $(ALLOWED_WARNINGS)

# Opt-in file-event latency check (not part of `make test`): real FSEvents watcher, lister and git CLI in a temp repo;
# create / rename / delete, 3 runs each, must reach the tree and the git panel within 1 s (CLAUDE.md §7); prints
# every measurement and min/median/max (`KITE-LATENCY` lines in the log).
perf-fs:
	TEST_RUNNER_KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-fs.log -- \
		$(XCODEBUILD) test -only-testing:KiteTests/WorkspaceLiveUpdatePerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-fs.log $(ALLOWED_WARNINGS)
	@grep 'KITE-LATENCY' $(LOG_DIR)/perf-fs.log

# Cold launch to first window, 3 new processes, min/median/max; fails over the 1 s budget (CLAUDE.md §7).
perf-launch: build
	scripts/measure-launch.sh $(APP_PRODUCT)

run: build
	open $(APP_PRODUCT)

lint:
	swiftformat --lint .

# Dev-time only (the app itself makes no network calls). OSV does not index SwiftTerm by commit,
# so check (1) the release tag still points at the pinned commit, (2) OSV advisories for that version.
audit:
	@test "$$(git ls-remote $(SWIFTTERM_REPO) refs/tags/v$(SWIFTTERM_VERSION) | cut -f1)" = "$(SWIFTTERM_REV)" \
		|| { echo "Tag v$(SWIFTTERM_VERSION) no longer points at $(SWIFTTERM_REV)"; exit 1; }
	@curl -fsS -X POST $(OSV_QUERY_URL) \
		-d '{"version":"$(SWIFTTERM_VERSION)","package":{"name":"github.com/migueldeicaza/SwiftTerm","ecosystem":"SwiftURL"}}' \
		| grep -q '"vulns"' \
		&& { echo "OSV reports vulnerabilities for SwiftTerm $(SWIFTTERM_VERSION)"; exit 1; } \
		|| echo "audit: tag v$(SWIFTTERM_VERSION) = $(SWIFTTERM_REV); OSV: no known vulnerabilities"

clean:
	rm -rf $(BUILD_DIR) $(PROJECT)
	@for pkg in $(PACKAGES); do rm -rf Packages/$$pkg/.build; done
