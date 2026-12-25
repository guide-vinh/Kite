# Kite — developer commands (see CLAUDE.md §10).
SHELL := /bin/bash
# Package versions are locked: scripts/app-package-pins.resolved (Sparkle, the app target's own package, DECISIONS N1;
# no kit has a remote dependency since TE-MIG-05). Every build/test checks Xcode's checkout against it (`verify-pins`). Updating Sparkle is an explicit step (its version in project.yml and its
# revision in the app lockfile), never a side effect.

PROJECT        := Kite.xcodeproj
SCHEME         := Kite
CONFIGURATION  := Debug
BUILD_DIR      := build
# Outside the checkout, so the test host never reads a privacy-protected folder (~/Documents) when the checkout is in
# one (ADR 2026-11-30 test-host-outside-documents; scripts/derived-data-path.sh). `make clean` removes it.
DERIVED_DATA   := $(shell scripts/derived-data-path.sh)
SOURCE_PKGS    := $(BUILD_DIR)/SourcePackages
APP_LOCKFILE   := scripts/app-package-pins.resolved
WORKSPACE_STATE := $(SOURCE_PKGS)/workspace-state.json
PACKAGES       := CoreKit ProcessKit GitKit FileSystemKit TerminalKit EditorKit
APP_PRODUCT    := $(DERIVED_DATA)/Build/Products/$(CONFIGURATION)/Kite.app
LOG_DIR        := $(BUILD_DIR)/logs
CHECK_WARNINGS := scripts/check-warnings.sh
# The terminal recorder must be absent from the normal app and present in `build-termrec` (brief T16 A5).
CHECK_RECORDER_SYMBOLS := scripts/check-recorder-symbols.sh
# The live-check hook (LIVEFREE, App/Services/LiveCheck) is Debug-only: present in `make build`, absent in Release.
CHECK_LIVECHECK_HOOKS  := scripts/check-livecheck-hooks.sh
ALLOWED_WARNINGS := scripts/allowed-warnings.txt
# Runs a command, tees its output to a log and exits with the command's status (make 3.81 ignores
# .SHELLFLAGS, so a plain `cmd | tee log` recipe would always succeed).
RUN_LOGGED     := scripts/run-logged.sh

OSV_QUERY_URL     := https://api.osv.dev/v1/query
# Sparkle (the updater, DECISIONS N1): exact version in project.yml, revision locked in $(APP_LOCKFILE).
SPARKLE_REPO      := https://github.com/sparkle-project/Sparkle
SPARKLE_REV       := 066e75a8b3e99962685d6a90cdd5293ebffd9261
SPARKLE_VERSION   := 2.9.1

XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(CONFIGURATION) \
	-destination 'platform=macOS' -derivedDataPath $(DERIVED_DATA) \
	-clonedSourcePackagesDirPath $(SOURCE_PKGS) \
	-disableAutomaticPackageResolution

# How many Swift Testing tests run at once in `make test` (packages and app): the machine's active CPU count.
# Unbounded, every test starts at once; a real-shell session test's 60 s time limit then runs while it waits behind
# the main-actor work of ~1000 other tests, which a slow 3-core CI VM (or this Mac under `taskpolicy -b`) does not
# finish in time (measured: 187 issues unbounded, 0 at width 4). Override: `make test TEST_PARALLEL_WIDTH=n`.
# The app test host receives it too (TEST_RUNNER_ prefix, checked in its environment), but the KiteTests target is
# not parallelizable in the scheme, so app tests already run one at a time (at most 3 in flight with or without it).
TEST_PARALLEL_WIDTH ?= $(shell sysctl -n hw.activecpu)
# TESTFOCUS (ADR 2026-12-09-tests-never-take-the-front): `make test` puts every test window wholly off screen, on any
# number of displays, as the one-display hosted runner always does, so no test window covers the person's apps on a
# second screen either (`TestHostScreenPolicy`, kits' `TestWindowScreen`). `make test TEST_HOST_SCREEN=` restores the
# ADR 2026-12-05 rule (the largest other screen). Tests that need the active app run hosted only (`HostedOnly`).
TEST_HOST_SCREEN ?= offscreen

.PHONY: fuzz-terminal fuzz-terminal-replay generate themes unicode-width hooks install-gate-hook verify-pins build test test-gates perf perf-fs perf-frames perf-editor perf-search perf-search-debug perf-chat perf-terminal-render perf-terminal soak-terminal perf-launch build-bench perf-launch-release perf-memory release-build install test-release-build-scripts test-live-check live-check-dry-run live-check run lint audit clean build-termrec run-termrec test-termrec scrub-claude replay-claude

generate: hooks
	xcodegen generate --quiet

# Regenerates the theme colorsets in App/Resources/Assets.xcassets from docs/design/themes/themes.json
# (ADR 0024). Not part of `make build`: run it after editing themes.json and commit the output.
themes:
	python3 -I scripts/generate-theme-assets.py

# Regenerates Packages/TerminalKit/Sources/TerminalCore/Unicode/UnicodeWidthTable.swift from the committed Unicode
# data in docs/third_party/unicode-15.0.0/ (ADR 0031 D4). Not part of `make build`: run it after changing the data or
# the generator and commit the output. `make lint` checks that the table is up to date.
unicode-width:
	python3 -I scripts/generate-unicode-width.py

# Conventional Commits check on every commit (scripts/git-hooks/commit-msg); cleanup after a merge into main
# (scripts/git-hooks/post-merge, scripts/clean-merged.sh).
hooks:
	git config core.hooksPath scripts/git-hooks

# Turns on the local gate's pre-push guard (scripts/pre-push-gate.sh, ADR 2026-12-03-the-gate-runs-locally): a push of
# main needs a passing scripts/gate-local.sh record. Never run automatically; `git config --unset kite.gateHook` undoes.
install-gate-hook: hooks
	git config kite.gateHook true

# Xcode writes the workspace's pins into the project's own Package.resolved; when the generated project has none, it
# may write them into a local package's folder instead. So the app lockfile is copied into the project first, and no
# local package may come out of the resolve with a lockfile (no kit has a remote dependency).
PROJECT_LOCKFILE := $(PROJECT)/project.xcworkspace/xcshareddata/swiftpm/Package.resolved

# The resolve every build and test needs; `verify-pins` adds the checks on its result. `build` and `test` depend on
# $(PIN_PREREQ): verify-pins by default; scripts/gate.sh passes PIN_PREREQ=resolve-pins and runs verify-pins as a
# report-only step after them (DECISIONS 2026-11-21).
PIN_PREREQ ?= verify-pins

.PHONY: resolve-pins
resolve-pins:
	@mkdir -p $(dir $(PROJECT_LOCKFILE)) && cp $(APP_LOCKFILE) $(PROJECT_LOCKFILE)
	@if python3 -I scripts/verify-pins.py --names-unlocked $(WORKSPACE_STATE) $(APP_LOCKFILE); then \
		echo "resolve-pins: $(WORKSPACE_STATE) names a package no lockfile has; Xcode writes it again"; \
		rm -f $(WORKSPACE_STATE); \
	fi
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -clonedSourcePackagesDirPath $(SOURCE_PKGS) \
		-resolvePackageDependencies -quiet

verify-pins: resolve-pins
	@stray="$$(ls Packages/*/Package.resolved 2> /dev/null)"; test -z "$$stray" \
		|| { echo "verify-pins: the resolve wrote $$stray, but no kit has a remote dependency"; exit 1; }
	python3 -I scripts/verify-pins.py $(WORKSPACE_STATE) $(APP_LOCKFILE)

# The heavy-build lock shared with the other project on this Mac (scripts/heavy-lock.sh, ADR
# 2026-12-10-shared-heavy-build-lock): `make build` and `make test` run again under it, prerequisites included, unless a
# caller already holds it (HEAVY_LOCK_HELD, e.g. the local gate) or KITE_HEAVY_LOCK=0. A wait over 90 min exits 75.
HEAVY_LOCK      := scripts/heavy-lock.sh
KITE_HEAVY_LOCK ?= 1
HEAVY_LOCK_WRAP := $(if $(filter 0,$(KITE_HEAVY_LOCK)),,$(if $(HEAVY_LOCK_HELD),,1))

ifeq ($(HEAVY_LOCK_WRAP),1)
build test:
	@$(HEAVY_LOCK) run "make $@ in $(notdir $(CURDIR))" -- $(MAKE) $@
else
# Zero-warning gate: any "warning:" line outside scripts/allowed-warnings.txt fails the target.
build: $(PIN_PREREQ)
	$(RUN_LOGGED) $(LOG_DIR)/build.log -- $(XCODEBUILD) build
	$(CHECK_WARNINGS) $(LOG_DIR)/build.log $(ALLOWED_WARNINGS)
	$(CHECK_RECORDER_SYMBOLS) $(APP_PRODUCT) absent
	$(CHECK_LIVECHECK_HOOKS) $(APP_PRODUCT) present

test: $(PIN_PREREQ) test-release-build-scripts test-dist-scripts test-render-scripts test-ci-scripts test-demo-scripts test-decisions test-live-check test-error-locale test-app-sources test-handover
	@for pkg in $(PACKAGES); do \
		echo "==> swift test $$pkg"; \
		KITE_TEST_HOST_SCREEN=$(TEST_HOST_SCREEN) \
		SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=$(TEST_PARALLEL_WIDTH) $(RUN_LOGGED) $(LOG_DIR)/test-$$pkg.log -- \
			swift test --package-path Packages/$$pkg --only-use-versions-from-resolved-file || exit 1; \
		$(CHECK_WARNINGS) $(LOG_DIR)/test-$$pkg.log $(ALLOWED_WARNINGS) || exit 1; \
	done
	TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=$(TEST_PARALLEL_WIDTH) \
		TEST_RUNNER_KITE_TEST_HOST_SCREEN=$(TEST_HOST_SCREEN) \
		$(RUN_LOGGED) $(LOG_DIR)/test-app.log -- $(XCODEBUILD) test
	$(CHECK_WARNINGS) $(LOG_DIR)/test-app.log $(ALLOWED_WARNINGS)
endif

# The rendering tests alone, on demand (ADR 2026-12-03-rendering-tests-do-not-block-the-gate): every suite with a
# `.tags(.rendering)` test, built and run once, the timing-budget tests skipped; prints the passed/failed counts. `make
# test` runs them too; the gate skips them (report only with KITE_GATE_RENDERING_REPORT=1).
.PHONY: test-rendering
test-rendering: $(PIN_PREREQ)
	scripts/run-rendering-tests.sh $(LOG_DIR)/test-rendering.log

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

# Opt-in chat transcript load and append times (not part of `make test`; CHATVIEW P1): invented 5 MB and 300 MB
# transcripts generated in a temp folder, release build. Prints KITE-CHAT-PERF lines.
perf-chat:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-chat.log -- \
		swift test -c release -Xswiftc -enable-testing --package-path Packages/ProcessKit \
		--filter ChatTranscriptPerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-chat.log $(ALLOWED_WARNINGS)
	@grep 'KITE-CHAT-PERF' $(LOG_DIR)/perf-chat.log

# Opt-in frame times of the own terminal renderer (not part of `make test`; ADR 0031 D10, brief T8): a 200x60 grid at
# 2x into an offscreen bitmap with mixed styled content; full redraw and one-line scrolling, 3 runs x 120 frames each,
# per-run median/max and min/median/max of the run medians (`KITE-RENDER-PERF` lines). No budget asserted yet.
# Built optimized like `perf-search`. Numbers in docs/slp/reports/T8-renderer.md.
perf-terminal-render:
	KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-terminal-render.log -- \
		swift test -c release -Xswiftc -enable-testing --package-path Packages/TerminalKit \
		--filter TerminalRenderPerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-terminal-render.log $(ALLOWED_WARNINGS)
	@grep 'KITE-RENDER-PERF' $(LOG_DIR)/perf-terminal-render.log

# Opt-in own-terminal baselines (not part of `make test`; ADR 0031 D10, spec §8 TE-PERF-01…06, brief T17): headless
# core throughput on 50 MB fixtures, `cat` of 50 MB in a real session, keystroke to glyph, the renderer's
# full redraw / scroll (`perf-terminal-render`'s suite), reflow, scrollback memory, idle CPU (30 s x 3), find, new tab,
# the layer's surface memory (brief T17-mem), and one 16 KiB parse slice of each amplifying sequence at the largest
# grid, whole and in work-bounded lock holds (brief T18 fix round 1; asserts a hold <= 50 ms, ADR 0031 D10).
# Built optimized like `perf-search`; one `swift test` per suite, in sequence, so no two measurements overlap. 3 runs
# each, min/median/max (`KITE-TERM-PERF` / `KITE-RENDER-PERF` lines, printed again at the end). No other budget asserted
# yet. Numbers in docs/slp/reports/T17-performance.md.
PERF_TERMINAL_SUITES := TerminalThroughputPerformanceTests TerminalCatPerformanceTests \
	TerminalKeystrokePerformanceTests TerminalRenderPerformanceTests TerminalReflowPerformanceTests \
	TerminalScrollbackMemoryTests TerminalIdlePerformanceTests TerminalFindPerformanceTests \
	TerminalNewTabPerformanceTests TerminalLayerMemoryPerformanceTests TerminalAmplificationPerformanceTests \
	AgentScrollbackMemoryTests AgentStreamingCostTests EngineMemoryPerformanceTests TerminalFindWordPerformanceTests \
	SelectionCopyPerformanceTests

perf-terminal:
	@for suite in $(PERF_TERMINAL_SUITES); do \
		echo "==> $$suite"; \
		KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-terminal-$$suite.log -- \
			swift test -c release -Xswiftc -enable-testing --package-path Packages/TerminalKit \
			--filter "$$suite" || exit 1; \
		$(CHECK_WARNINGS) $(LOG_DIR)/perf-terminal-$$suite.log $(ALLOWED_WARNINGS) || exit 1; \
	done
	@for suite in $(PERF_TERMINAL_SUITES); do \
		grep -hE 'KITE-((TERM|RENDER)-PERF|AGENT) ' $(LOG_DIR)/perf-terminal-$$suite.log || exit 1; \
	done

# Opt-in long-running output soak (not part of `make test`, `make perf-terminal` or the gate; G10): four generated
# streams (agent turns, a fast log, a full-screen TUI redraw, long lines) fed at once into four real Kite sessions
# through their output pumps, every view drawn at the refresh rate, for SOAK_SECONDS (default 8 hours; `make
# soak-terminal SOAK_SECONDS=600` for a dry run). Every SOAK_SAMPLE_SECONDS one `KITE-SOAK sample` line (footprint,
# main-thread gaps over 50 ms, frames) and one `KITE-SOAK stream` line per session (scrollback against its caps, the
# restore record's size); then the worst gaps. Headless: no window is ordered on screen. Built optimized like
# `perf-terminal`. Numbers in docs/slp/reports/G10.md.
SOAK_SECONDS        := 28800
SOAK_SAMPLE_SECONDS := 60

soak-terminal:
	KITE_SOAK_SECONDS=$(SOAK_SECONDS) KITE_SOAK_SAMPLE_SECONDS=$(SOAK_SAMPLE_SECONDS) \
		$(RUN_LOGGED) $(LOG_DIR)/soak-terminal.log -- \
		swift test -c release -Xswiftc -enable-testing --package-path Packages/TerminalKit \
		--only-use-versions-from-resolved-file --filter TerminalSoakTests
	$(CHECK_WARNINGS) $(LOG_DIR)/soak-terminal.log $(ALLOWED_WARNINGS)
	@grep -E '^KITE-SOAK (gap|end) ' $(LOG_DIR)/soak-terminal.log

# Opt-in long fuzz run of the own terminal core (not part of `make test`; spec "Test strategy" D, brief T18): every
# fuzz family of `make test` (parser random/grammar, screen random/grammar, scrollback, reflow x3, mouse) round-robin
# on parallel workers for FUZZ_SECONDS (default 10 minutes; `make fuzz-terminal FUZZ_SECONDS=60`). Input i of a
# family has the same seed as in `make test`. Fails on an invariant violation or a hang (an input over
# `LongFuzzConfiguration.hangThreshold`), naming family, seed and index; prints one `KITE-FUZZ` line per family and
# a total. Built optimized like `perf-terminal` (bounds and overflow checks stay on; the core has no `assert`).
FUZZ_SECONDS := 600
FUZZ_SWIFT_TEST := swift test -c release -Xswiftc -enable-testing --package-path Packages/TerminalKit \
	--only-use-versions-from-resolved-file --filter LongFuzzTests

fuzz-terminal: verify-pins
	KITE_FUZZ_SECONDS=$(FUZZ_SECONDS) $(RUN_LOGGED) $(LOG_DIR)/fuzz-terminal.log -- $(FUZZ_SWIFT_TEST) \
		|| { grep -E '^KITE-FUZZ(-FAILURE|-HANG)? ' $(LOG_DIR)/fuzz-terminal.log; exit 1; }
	$(CHECK_WARNINGS) $(LOG_DIR)/fuzz-terminal.log $(ALLOWED_WARNINGS)
	@grep -E '^KITE-FUZZ ' $(LOG_DIR)/fuzz-terminal.log

# Replays inputs of the long fuzz run. Same optimized build as `fuzz-terminal`.
#   FUZZ_REPLAY=<family>:<index>        one input (the exact command is printed with every failure or hang);
#   FUZZ_REPLAY=<family>:<from>-<to>    that family's inputs from..to;
#   FUZZ_REPLAY=all:<from>-<to>         every family's inputs from..to, index by index (a worker's order).
# Crash (a trap ends `make fuzz-terminal` with no KITE-FUZZ summary): take the last KITE-FUZZ-PROGRESS line of
# build/logs/fuzz-terminal.log. Every input below its `replay-from` ended; the crash is at or after it. Take `to` =
# replay-from + (the difference of the `replay-from` of the last two progress lines) x 2 (or the end of the run's
# indices). Run `FUZZ_REPLAY=all:<from>-<to>`: it crashes too. Halve the range (`all:<from>-<mid>`, then the half that
# still crashes) until one index is left, then `FUZZ_REPLAY=<family>:<index>` for each family to name the input.
fuzz-terminal-replay: verify-pins
	@test -n "$(FUZZ_REPLAY)" || { echo "usage: make fuzz-terminal-replay FUZZ_REPLAY=<family|all>:<index>[-<to>]"; exit 1; }
	KITE_FUZZ_REPLAY=$(FUZZ_REPLAY) $(RUN_LOGGED) $(LOG_DIR)/fuzz-terminal-replay.log -- $(FUZZ_SWIFT_TEST)
	$(CHECK_WARNINGS) $(LOG_DIR)/fuzz-terminal-replay.log $(ALLOWED_WARNINGS)
	@grep -E '^KITE-FUZZ-REPLAY ' $(LOG_DIR)/fuzz-terminal-replay.log

# Opt-in file-event latency check (not part of `make test`): real FSEvents watcher, lister and git CLI in a temp repo;
# create / rename / delete, 3 runs each, must reach the tree and the git panel within 1 s (CLAUDE.md §7); prints
# every measurement and min/median/max (`KITE-LATENCY` lines in the log).
perf-fs:
	TEST_RUNNER_KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-fs.log -- \
		$(XCODEBUILD) test -only-testing:KiteTests/WorkspaceLiveUpdatePerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-fs.log $(ALLOWED_WARNINGS)
	@grep 'KITE-LATENCY' $(LOG_DIR)/perf-fs.log

# Opt-in frame-time check (not part of `make test`, brief 27 round 2): the full project window on screen in the test
# host, editor scroll and terminal stream, 3 runs of 240 refreshes each; prints `KITE-FRAMES` lines (refresh interval,
# main-thread work per frame, window server CPU) and min/median/max of the per-run means. Fakes only, no input.
perf-frames:
	TEST_RUNNER_KITE_PERF_TESTS=1 $(RUN_LOGGED) $(LOG_DIR)/perf-frames.log -- \
		$(XCODEBUILD) test -only-testing:KiteTests/ShellFramePerformanceTests
	$(CHECK_WARNINGS) $(LOG_DIR)/perf-frames.log $(ALLOWED_WARNINGS)
	@grep 'KITE-FRAMES' $(LOG_DIR)/perf-frames.log

# Cold launch to first window, 3 new processes, min/median/max; fails over the 1 s budget (CLAUDE.md §7).
perf-launch: build
	scripts/measure-launch.sh $(APP_PRODUCT)

# Bench variant for the Release launch/memory targets (docs/slp/briefs/26-benchmark.md): a Release build renamed at
# build time (bundle id + BENCH_ID_SUFFIX; Bundle.main, so the logger subsystem and the preferences domain, follow it),
# in its own derived data so it never replaces the Debug product or a Release build of the original id. Launched in
# place: no copy, no re-signing. Same zero-warning gate as `make build`. `make clean` removes it (under BUILD_DIR).
# Built without the hardened runtime: ad-hoc signed with it, dyld's library validation refuses the embedded
# Sparkle.framework ("different Team IDs") and the bench app dies at launch. The shipped app is Developer ID signed.
BENCH_ID_SUFFIX    := .bench
BENCH_DERIVED_DATA := $(BUILD_DIR)/DerivedData-bench
BENCH_PRODUCT      := $(BENCH_DERIVED_DATA)/Build/Products/Release/Kite.app

build-bench: verify-pins
	@app_id="$$(sed -n 's/^ *PRODUCT_BUNDLE_IDENTIFIER: *//p' project.yml | head -n 1)"; \
	test -n "$$app_id" || { echo "build-bench: no PRODUCT_BUNDLE_IDENTIFIER in project.yml"; exit 1; }; \
	$(RUN_LOGGED) $(LOG_DIR)/build-bench.log -- \
		xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-destination 'platform=macOS' -derivedDataPath $(BENCH_DERIVED_DATA) \
		-clonedSourcePackagesDirPath $(SOURCE_PKGS) \
		-disableAutomaticPackageResolution \
		build PRODUCT_BUNDLE_IDENTIFIER="$$app_id$(BENCH_ID_SUFFIX)" KITE_SPARKLE_FEED_URL= ENABLE_HARDENED_RUNTIME=NO
	$(CHECK_WARNINGS) $(LOG_DIR)/build-bench.log $(ALLOWED_WARNINGS)

# Cold launch to first window of the bench variant (Release): 3 new processes, min/median/max, fails over the 1 s
# budget (scripts/measure-launch.sh, unchanged). Its preferences and saved state are removed afterwards; the user's
# own Kite is never touched.
perf-launch-release: build-bench
	scripts/measure-launch-bench.sh $(BENCH_PRODUCT)

# Idle memory (phys_footprint after 10 s) and idle CPU (cputime delta over 30 s) of the bench variant with this
# repository open and one terminal tab; 3 runs, min/median/max (scripts/measure-idle.sh).
perf-memory: build-bench
	scripts/measure-idle.sh $(BENCH_PRODUCT)

# Release app for daily use (brief 41 A1): Release configuration, real bundle id, ad-hoc signed as configured in
# project.yml, in its own derived data (never replaces the Debug product or the bench build), copied to
# build/release/Kite.app. Built with project.yml's MARKETING_VERSION and bundle id as the Release build sees them
# (scripts/project-setting.sh) and its CURRENT_PROJECT_VERSION as is (scripts/build-number.py current), the build number
# of the last release: only `make release` takes the next number and writes it, so every release is newer than any
# local build and Sparkle offers it (DECISIONS 2026-11-19). Same zero-warning and recorder gates as `make build`, then
# `codesign --verify` and an Info.plist read-back (scripts/finish-release.sh). project.yml is never changed.
RELEASE_DERIVED_DATA := $(BUILD_DIR)/DerivedData-release
RELEASE_BUILT        := $(RELEASE_DERIVED_DATA)/Build/Products/Release/Kite.app
RELEASE_DIR          := $(BUILD_DIR)/release
RELEASE_APP          := $(RELEASE_DIR)/Kite.app
BUILD_NUMBER         := python3 -I scripts/build-number.py
PROJECT_SETTING      := scripts/project-setting.sh project.yml Kite

release-build: verify-pins
	@app_id="$$($(PROJECT_SETTING) PRODUCT_BUNDLE_IDENTIFIER)" || exit 1; \
	version="$$($(PROJECT_SETTING) MARKETING_VERSION)" || exit 1; \
	test -n "$$app_id" || { echo "release-build: no PRODUCT_BUNDLE_IDENTIFIER in project.yml"; exit 1; }; \
	test -n "$$version" || { echo "release-build: no MARKETING_VERSION in project.yml"; exit 1; }; \
	build="$$($(BUILD_NUMBER) current project.yml)" || exit 1; \
	echo "release-build: building $$app_id $$version (build $$build)"; \
	$(RUN_LOGGED) $(LOG_DIR)/release-build.log -- \
		xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-destination 'platform=macOS' -derivedDataPath $(RELEASE_DERIVED_DATA) \
		-clonedSourcePackagesDirPath $(SOURCE_PKGS) \
		-disableAutomaticPackageResolution \
		build CURRENT_PROJECT_VERSION="$$build" || exit 1; \
	$(CHECK_WARNINGS) $(LOG_DIR)/release-build.log $(ALLOWED_WARNINGS) || exit 1; \
	$(CHECK_RECORDER_SYMBOLS) $(RELEASE_BUILT) absent || exit 1; \
	$(CHECK_LIVECHECK_HOOKS) $(RELEASE_BUILT) absent || exit 1; \
	scripts/finish-release.sh $(RELEASE_BUILT) $(RELEASE_DIR) "$$app_id" "$$version" "$$build" || exit 1

# Copies build/release/Kite.app (from `make release-build`; this target never builds and never changes project.yml)
# to $(KITE_INSTALL_DIR) (default ~/Applications, resolved from $HOME at run time, created if missing). Refuses while
# that copy is running. Agents never run this target (brief 41 A2); `make test-release-build-scripts` tests the script on
# temporary folders.
KITE_INSTALL_DIR ?= $(HOME)/Applications

install:
	scripts/install-app.sh $(RELEASE_APP) "$(KITE_INSTALL_DIR)"

# Fast self-test of the release scripts (scripts/install-app.sh, scripts/build-number.py) on temporary folders only;
# part of `make test`. No build, no launch of the app.
test-release-build-scripts:
	scripts/test-release-build-scripts.sh

# Live-check harness (brief LC1, scripts/live-check, `kite-live-check --help`): runs the live checks on a renamed copy
# of a given Kite.app (bundle id com.kite.app.agentcheck, executable KiteAgentCheck) under
# <main checkout>/build/live-check/agent/, never on the user's Kite. `test-live-check` runs the pure-part tests (part of
# `make test`; no launch, no input). `live-check-dry-run APP=<Kite.app>` makes the copy (Sparkle's automatic checks
# and updates off in its Info.plist and its own preferences domain, read back) and the fixtures, runs the focus guard
# self-test and cleans up: it launches nothing and sends no input. `live-check APP=<Kite.app> LOCK_OWNER=<owner>
# [CHECKS=A,B,...|terminal] [APPEARANCE=light|dark] [ROUND=LC1]` is the live run (CHECKS=terminal = the terminal rows):
# it refuses unless build/heavy.lock/owner equals
# LOCK_OWNER, holds sleep off with caffeinate, launches the copy by path, sends guarded input to it only, pauses while
# the screen is locked or another app is frontmost (the check then runs again), stops at once on any internet socket
# of the copy, writes evidence to build/evidence/<ROUND, default LC2>/<stamp>/, and always cleans up. Screenshots are
# taken only while the copy is frontmost and its window on screen (else skipped, reason logged), and every row starts
# without remembered terminal tabs (terminal.openTabs deleted from the copy's domain, read back). Exit: 0 no fail,
# 1 a check failed, 2 aborted, 3 setup/usage error, 4 the copy used the network.
LIVE_CHECK_PKG   := scripts/live-check
LIVE_CHECK_BUILD := swift build -c release --package-path $(LIVE_CHECK_PKG)

test-live-check:
	$(RUN_LOGGED) $(LOG_DIR)/test-live-check.log -- swift test --package-path $(LIVE_CHECK_PKG)
	$(CHECK_WARNINGS) $(LOG_DIR)/test-live-check.log $(ALLOWED_WARNINGS)

live-check-dry-run:
	@test -n "$(APP)" || { echo "usage: make live-check-dry-run APP=<path to Kite.app>"; exit 3; }
	$(RUN_LOGGED) $(LOG_DIR)/build-live-check.log -- $(LIVE_CHECK_BUILD)
	$(CHECK_WARNINGS) $(LOG_DIR)/build-live-check.log $(ALLOWED_WARNINGS)
	"$$($(LIVE_CHECK_BUILD) --show-bin-path)/kite-live-check" dry-run --app "$(APP)"

live-check:
	@test -n "$(APP)" -a -n "$(LOCK_OWNER)" \
		|| { echo "usage: make live-check APP=<Kite.app> LOCK_OWNER=<owner> [CHECKS=A,B|terminal] [APPEARANCE=dark] [ROUND=LC1] [MODE=classic]"; exit 3; }
	$(RUN_LOGGED) $(LOG_DIR)/build-live-check.log -- $(LIVE_CHECK_BUILD)
	$(CHECK_WARNINGS) $(LOG_DIR)/build-live-check.log $(ALLOWED_WARNINGS)
	"$$($(LIVE_CHECK_BUILD) --show-bin-path)/kite-live-check" run --app "$(APP)" --lock-owner "$(LOCK_OWNER)" \
		$(if $(CHECKS),--checks "$(CHECKS)") $(if $(APPEARANCE),--appearance "$(APPEARANCE)") \
		$(if $(ROUND),--round "$(ROUND)") $(if $(MODE),--mode "$(MODE)")

# Developer ID builds and Sparkle releases on this Mac (brief N1; scripts/dist.sh, configuration in scripts/dist.conf:
# team id, notary profile, releases repo). The signing identity is resolved at run time from
# `security find-identity -v -p codesigning` by the team id; no certificate name or Apple ID is stored.
.PHONY: verify-sign dist notarize release test-dist-scripts

# Release build of project.yml's version and build number (nothing bumped, project.yml unchanged) in
# build/DerivedData-dist, copied to build/verify-sign/Kite.app, Developer ID signed (nested code inside-out, hardened
# runtime, no get-task-allow), then codesign --verify --deep --strict and spctl (printed; it rejects until notarized).
# Signs with --timestamp=none, so a run sends nothing to Apple's timestamp server; `make dist` uses the secure
# timestamp. No notarization.
verify-sign: generate verify-pins
	scripts/dist.sh verify-sign

# make dist VERSION=x.y.z: Release build with that version and the next build number (the gates of `make release-build`),
# Developer ID signature, notarization (notarytool keychain profile), staple, zip check (no AppleDouble entries; a
# plain unzip gives an app that verifies), signed and notarized disk image, Sparkle sign_update, appcast item, then
# publish to the releases repo, the Kite repo itself: one `gh release create v<x.y.z>` with Kite-<x.y.z>-macOS.zip,
# Kite-<x.y.z>.dmg and the full appcast.xml as assets (the app reads releases/latest/download/appcast.xml); while KITE_LEGACY_RELEASES_REPO is set in
# dist.conf (the bridge release; removed after 0.1.7, an archived legacy repo is refused), also the old way to that repo.
# Before anything is published: scripts/release-checks.sh (quarantined zip and DMG through syspolicy_check and spctl,
# minos <= 14.0 on every Mach-O, CFBundleVersion == sparkle:version, Team ID and SUPublicEDKey of the previous
# release's app) and scripts/smoke-launch.sh (the app of the final zip opened ~15 s with a throwaway home; its window
# shows in front meanwhile).
# Refuses a dirty tree and a version not greater than project.yml's; writes the new version and build number into
# project.yml only after a successful publish (commit it). Output in build/dist/<x.y.z>/.
# Both targets regenerate the project first, so a key pasted into project.yml reaches the build; a real dist refuses an
# empty KITE_SPARKLE_PUBLIC_KEY (that release could never update itself).
# DRY_RUN=1: no network, no notarization, no sign_update, nothing published, project.yml unchanged; prints the publish
# commands and every file it made. Agents only ever run it with DRY_RUN=1.
dist: generate verify-pins
	@test -n "$(VERSION)" || { echo "usage: make dist VERSION=x.y.z [DRY_RUN=1]"; exit 2; }
	@case "$(DRY_RUN)" in 1) flag=--dry-run ;; ""|0) flag= ;; *) echo "dist: DRY_RUN must be 1 or 0"; exit 2 ;; esac; \
	scripts/dist.sh dist "$(VERSION)" $$flag

# make notarize [DRY_RUN=1]: a notarized local build without publishing. Release build of project.yml's current version
# with the next build number (same gates as `make dist`), Developer ID signature, notarization, staple, validate, spctl,
# zip and its check, notarized disk image; no sign_update, appcast, gh or git push, project.yml unchanged. Output in build/notarize/<version>/.
# DRY_RUN=1: no network; prints the notarize and staple commands instead of running them.
notarize: generate verify-pins
	@case "$(DRY_RUN)" in 1) flag=--dry-run ;; ""|0) flag= ;; *) echo "notarize: DRY_RUN must be 1 or 0"; exit 2 ;; esac; \
	scripts/dist.sh notarize $$flag

# make release [DRY_RUN=1]: the interactive release (scripts/release.sh): asks for the version (suggests the next patch),
# checks the tree and the gate binding (a passing scripts/gate-local.sh record of HEAD, scripts/gate-record.sh; a dry
# run only warns), confirms, runs scripts/dist.sh dist, probes the published feed (scripts/feed-probe.sh: feed, enclosure,
# EdDSA signature against the previous app's key, zip check, legacy feed), then commits project.yml. Does not push the
# source repo.
release: generate verify-pins
	@case "$(DRY_RUN)" in 1) flag=--dry-run ;; ""|0) flag= ;; *) echo "release: DRY_RUN must be 1 or 0"; exit 2 ;; esac; \
	scripts/release.sh $$flag

# Fast self-test of scripts/developer-id.sh, scripts/dist-tool.py, scripts/dist.sh, scripts/release.sh and the RELCHECK
# scripts (release-checks, smoke-launch, feed-probe, gate-record, ed25519-verify) on temporary folders with stubs (no
# build, no network, no keychain, no window); part of `make test`.
test-dist-scripts:
	scripts/test-developer-id.sh
	scripts/test-dist-tool.sh
	scripts/test-dist.sh
	scripts/test-release.sh
	scripts/test-release-checks.sh

# Render tools (brief RV1-P2): developer tools, no build of the app.
.PHONY: render-suites render-diff test-render-scripts
RENDER_DIFF_PACKAGE := scripts/render-diff
BASE ?= main
TOLERANCE ?= 0

# make render-suites [BASE=rev]: the snapshot suites that host the code changed since the merge base of BASE and HEAD
# (committed, uncommitted and untracked), a reason line each, then the scripts/render/run-renders.sh command (with
# KITE_RENDER_FULL=1 when shared chrome changed). Selects every suite when unsure (a non-Swift change, a file without
# a type); docs alone select none.
render-suites:
	python3 -I scripts/render/suites-for-changes.py --base "$(BASE)" --full-matrix-hint

# make render-diff A=<dir> B=<dir> [TOLERANCE=n]: compares two render folders (release build of scripts/render-diff):
# counts, one line per cluster of changed images (same region, or same screen nearby), outliers, text and one-sided
# files. Succeeds also when the folders differ (the tool exits 1 then); fails on a usage or folder error.
render-diff:
	@test -n "$(A)" -a -n "$(B)" || { echo "usage: make render-diff A=<dir> B=<dir> [TOLERANCE=n]"; exit 2; }
	swift build -c release --package-path $(RENDER_DIFF_PACKAGE) --product render-diff
	"$$(swift build -c release --package-path $(RENDER_DIFF_PACKAGE) --show-bin-path)/render-diff" "$(A)" "$(B)" \
		--tolerance "$(TOLERANCE)" || [ $$? -eq 1 ]

# Fast self-test of the render tools on temporary folders (a fake git repository, a stub xcodebuild) and the
# render-diff package's Swift tests; part of `make test`. Reads no global git configuration and renders nothing.
test-render-scripts:
	scripts/test-render-scripts.sh

# Remote gate on a GitHub-hosted macOS runner (CI1/CI2, .github/workflows/gate.yml): self-test of scripts/gate-remote.sh
# with stub git/gh (name validation, push, picking the run the push created, watch retries, conclusions, download,
# cleanup; shellcheck when installed), of the local gate and the gate workflow, and of the live-pointer job's red/green
# decision (scripts/test-pointer-verdict.sh), of the cleanup after merges (scripts/test-clean-merged.sh), and of the shared
# heavy-build lock (scripts/test-heavy-lock.sh, a temp lock path only). Part of `make test`.
.PHONY: test-ci-scripts
test-ci-scripts:
	scripts/test-gate-remote.sh
	scripts/test-gate-local.sh
	scripts/test-gate-workflow.sh
	scripts/test-pointer-verdict.sh
	scripts/test-gate-verdict.sh
	scripts/test-ci-retry.sh
	scripts/test-requeue-run.sh
	scripts/test-check-rendering-tags.sh
	scripts/test-check-test-focus.sh
	scripts/test-gate-hosted-only.sh
	scripts/test-clean-merged.sh
	scripts/test-check-evidence-size.sh
	scripts/test-heavy-lock.sh

# Decision records (one file each, docs/decisions/YYYY-MM/YYYY-MM-DD-<slug>.md; ADR 2026-11-26). `make decisions`
# prints them all, numbered ADRs too, newest first (date, title, path); the index is never committed. The layout check
# is part of `make test`.
.PHONY: decisions test-decisions
decisions:
	@python3 -I scripts/decisions.py index

test-decisions:
	scripts/test-decisions.sh

# Error-language guard (RV-REL3): App and TerminalUI keep typed errors and word them with the view's locale; no
# `.localizedDescription` / `.errorDescription` turned into a String for the UI. Self-test plus the real tree.
.PHONY: test-error-locale
test-error-locale:
	scripts/test-check-error-locale.sh

# Source guards that read the repository (cursor stack, no permanent delete, Vietnamese "folder"): run here under the
# terminal, never in the hosted test bundle, whose host must not read a checkout in ~/Documents (ADR 2026-11-30
# test-host-outside-documents). Self-test (sabotaged copies) plus the real tree. Part of `make test`.
.PHONY: test-app-sources
test-app-sources:
	scripts/test-check-app-sources.sh
	scripts/test-check-livecheck-hooks.sh

# Judges a handed-over task (docs/process/handover-checklist.md): make handover-check REF=<branch or commit>
# WORK=<task folder> [BASE=<ref>]. `test-handover` is its self-test (throwaway repository, stub gh, no network), part of
# `make test`.
.PHONY: handover-check test-handover
handover-check:
	@scripts/handover-check.sh "$(REF)" --work "$(WORK)" --base "$(or $(BASE),main)"

test-handover:
	scripts/test-handover-check.sh

# TEMB second guard: the TerminalEmbedDemo target depends on the TerminalUI product only (sabotaged copies must fail).
# Part of `make test`.
.PHONY: test-demo-scripts
test-demo-scripts:
	scripts/test-demo-dependencies.sh

run: build
	open $(APP_PRODUCT)

# Local terminal recordings (brief T16, DECISIONS Q8): recordings stay on this machine, in the ignored recordings/
# folder, and are never committed (scripts/check-no-tracked-recordings.sh, run by `make lint` and the pre-commit hook).
# The recorder exists only in builds with -DKITE_TERMINAL_RECORDER; `make build` proves it is absent from the normal
# app (scripts/check-recorder-symbols.sh), `build-termrec` proves the same check finds it in the recorder build.
RECORDER_FLAG         := -DKITE_TERMINAL_RECORDER
TERMREC_ID_SUFFIX     := .termrec
TERMREC_DISPLAY_NAME  := Kite TermRec
TERMREC_DERIVED_DATA  := $(BUILD_DIR)/DerivedData-termrec
TERMREC_PRODUCT       := $(TERMREC_DERIVED_DATA)/Build/Products/$(CONFIGURATION)/Kite.app
TERMREC_RAW_DIR       := recordings/claude/raw
TERMREC_DIR_VARIABLE  := KITE_TERMREC_DIR
# The flag pair of every recorder test target (round B's local targets use the same pair, so switching between them
# does not rebuild the package again).
TERMREC_TEST_FLAGS    := -Xswiftc $(RECORDER_FLAG) -Xswiftc -DKITE_LOCAL_RECORDINGS

# The recorder build: Debug, own derived data, bundle id + TERMREC_ID_SUFFIX (its own preferences domain and saved
# state), display name TERMREC_DISPLAY_NAME (the executable and Kite.app keep their names). Same zero-warning gate as
# `make build`, then the symbol check in `present` mode.
build-termrec: verify-pins
	@app_id="$$(sed -n 's/^ *PRODUCT_BUNDLE_IDENTIFIER: *//p' project.yml | head -n 1)"; \
	test -n "$$app_id" || { echo "build-termrec: no PRODUCT_BUNDLE_IDENTIFIER in project.yml"; exit 1; }; \
	$(RUN_LOGGED) $(LOG_DIR)/build-termrec.log -- \
		xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(CONFIGURATION) \
		-destination 'platform=macOS' -derivedDataPath $(TERMREC_DERIVED_DATA) \
		-clonedSourcePackagesDirPath $(SOURCE_PKGS) \
		-disableAutomaticPackageResolution \
		build PRODUCT_BUNDLE_IDENTIFIER="$$app_id$(TERMREC_ID_SUFFIX)" \
		KITE_DISPLAY_NAME="$(TERMREC_DISPLAY_NAME)" OTHER_SWIFT_FLAGS='$$(inherited) $(RECORDER_FLAG)'
	$(CHECK_WARNINGS) $(LOG_DIR)/build-termrec.log $(ALLOWED_WARNINGS)
	$(CHECK_RECORDER_SYMBOLS) $(TERMREC_PRODUCT) present

# Launches the recorder build (by its path, never by name) with KITE_TERMREC_DIR set to the ignored raw folder.
# Every Kite-engine terminal tab of that app is recorded. Agents never run this target; the user does.
run-termrec: build-termrec
	@git check-ignore -q $(TERMREC_RAW_DIR) \
		|| { echo "run-termrec: $(TERMREC_RAW_DIR) is not ignored by git; refusing to record"; exit 1; }
	@mkdir -p -m 0700 $(TERMREC_RAW_DIR)
	@raw_dir="$$(cd $(TERMREC_RAW_DIR) && pwd -P)"; \
	echo "run-termrec: recordings go to $$raw_dir; every Kite-engine terminal tab is recorded"; \
	open -n --env $(TERMREC_DIR_VARIABLE)="$$raw_dir" $(TERMREC_PRODUCT)

# Opt-in recorder tests (not part of `make test`): the TerminalKit tests compiled with the recorder flags, filtered to
# the recorder and the local recordings suites (the latter on synthetic temp folders). The two entry suites of
# scrub-claude/replay-claude are skipped here: they read the user's recordings and fail without them. Uses the
# package's normal .build, so switching between this target and `make test` forces a rebuild of the package.
CLAUDE_ENTRY_SUITES   := LocalClaude(Scrub|Replay)EntryTests
test-termrec: verify-pins
	$(RUN_LOGGED) $(LOG_DIR)/test-termrec.log -- \
		swift test --package-path Packages/TerminalKit --only-use-versions-from-resolved-file \
		$(TERMREC_TEST_FLAGS) --filter 'TerminalRecorder|LocalClaude' --skip '$(CLAUDE_ENTRY_SUITES)'
	$(CHECK_WARNINGS) $(LOG_DIR)/test-termrec.log $(ALLOWED_WARNINGS)

# Local Claude recordings (brief T16 B4; procedure in docs/recording-procedure.md). Never part of `make test`,
# never skipped silently: scripts/check-claude-recordings.sh fails with a clear message when there is nothing to work
# on, the entry test fails when KITE_CLAUDE_RECORDINGS or the files are missing, and the log must show the entry's
# final "done" line. Same flag pair and .build as test-termrec. CLAUDE_RECORDINGS_DIR may be overridden on the command
# line (e.g. a temporary folder); it holds raw/, scrubbed/, reports/ and the optional extra-secrets.txt.
CLAUDE_RECORDINGS_DIR      ?= recordings/claude
CLAUDE_RECORDINGS_VARIABLE := KITE_CLAUDE_RECORDINGS
CHECK_CLAUDE_RECORDINGS    := scripts/check-claude-recordings.sh
CLAUDE_TEST                := swift test --package-path Packages/TerminalKit --only-use-versions-from-resolved-file \
	$(TERMREC_TEST_FLAGS)

# raw/*.termrec -> scrubbed/ (0600): scrub, re-validate the sequence structure, verify. Prints file names and counts.
scrub-claude:
	@claude_dir="$$($(CHECK_CLAUDE_RECORDINGS) scrub-claude $(CLAUDE_RECORDINGS_DIR) raw \
		'record first with make run-termrec')" || exit 1; \
	$(MAKE) --no-print-directory verify-pins || exit 1; \
	$(CLAUDE_RECORDINGS_VARIABLE)="$$claude_dir" $(RUN_LOGGED) $(LOG_DIR)/scrub-claude.log -- \
		$(CLAUDE_TEST) --filter LocalClaudeScrubEntryTests || exit 1
	$(CHECK_WARNINGS) $(LOG_DIR)/scrub-claude.log $(ALLOWED_WARNINGS)
	@grep -q '^LocalClaude scrub: done' $(LOG_DIR)/scrub-claude.log \
		|| { echo "scrub-claude: the entry test did not run (no 'done' line in the log)"; exit 1; }

# scrubbed/*.termrec -> reports/<name>.txt (0600): re-verify, sequence extraction. Prints counts per category and the
# decision paragraph only.
replay-claude:
	@claude_dir="$$($(CHECK_CLAUDE_RECORDINGS) replay-claude $(CLAUDE_RECORDINGS_DIR) scrubbed \
		'run make scrub-claude first')" || exit 1; \
	$(MAKE) --no-print-directory verify-pins || exit 1; \
	$(CLAUDE_RECORDINGS_VARIABLE)="$$claude_dir" $(RUN_LOGGED) $(LOG_DIR)/replay-claude.log -- \
		$(CLAUDE_TEST) --filter LocalClaudeReplayEntryTests || exit 1
	$(CHECK_WARNINGS) $(LOG_DIR)/replay-claude.log $(ALLOWED_WARNINGS)
	@grep -q '^LocalClaude replay: done' $(LOG_DIR)/replay-claude.log \
		|| { echo "replay-claude: the entry test did not run (no 'done' line in the log)"; exit 1; }

lint:
	@want=$$(cut -d' ' -f1 .swiftformat-version); have=$$(swiftformat --version); [ "$$have" = "$$want" ] \
		|| { echo "lint: swiftformat $$have, the pinned version is $$want (.swiftformat-version)"; exit 1; }
	# --config: gate-local's checkout sits under build/, which the main checkout's .swiftformat excludes (PIN0120).
	swiftformat --lint . --cache ignore --config .swiftformat # no cache: a stale one once passed failing files
	scripts/check-terminal-core-imports.sh
	scripts/check-recorder-sources.sh
	scripts/check-no-tracked-recordings.sh
	python3 -I scripts/generate-unicode-width.py --check

# Dev-time only (the app's only network use is Sparkle's update check, DECISIONS N1). OSV does not index Sparkle by
# commit, so check (1) the release tag still points at the pinned commit, (2) OSV advisories for that version.
audit:
	@test "$$(git ls-remote $(SPARKLE_REPO) refs/tags/$(SPARKLE_VERSION) | cut -f1)" = "$(SPARKLE_REV)" \
		|| { echo "Tag $(SPARKLE_VERSION) no longer points at $(SPARKLE_REV)"; exit 1; }
	@curl -fsS -X POST $(OSV_QUERY_URL) \
		-d '{"version":"$(SPARKLE_VERSION)","package":{"name":"github.com/sparkle-project/Sparkle","ecosystem":"SwiftURL"}}' \
		| grep -q '"vulns"' \
		&& { echo "OSV reports vulnerabilities for Sparkle $(SPARKLE_VERSION)"; exit 1; } \
		|| echo "audit: tag $(SPARKLE_VERSION) = $(SPARKLE_REV); OSV: no known vulnerabilities"

clean:
	@test -n "$(DERIVED_DATA)" || { echo "clean: scripts/derived-data-path.sh printed nothing"; exit 1; }
	rm -rf $(BUILD_DIR) $(PROJECT) "$(DERIVED_DATA)"
	@for pkg in $(PACKAGES); do rm -rf Packages/$$pkg/.build; done
