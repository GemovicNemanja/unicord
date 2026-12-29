.DEFAULT_GOAL := help
.PHONY: help check fmt fmt-check lint test build app app-signed app-test test-macos snapshots release eval perf sample sample-check

help: ## Show the available targets
	@awk 'BEGIN {FS = ":.*?## "; printf "Usage: make <target>\n\nTargets:\n"} \
	/^[a-zA-Z_-]+:.*?## / {printf "  %-13s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

SWIFT_DIRS = Sources Tests apps

.PHONY: setup conventions private-check test-scripts size
REPOSITORY_CHECKS = conventions private-check
SCRIPT_TESTS = test-scripts
# Keel's repository tooling, vendored at one release by its sync.sh and never edited here
# (scripts/keel/README.md). Its scripts read unicord.keel.json, the product file.
KEEL = scripts/keel

# The hooks are copies in the clone's own git folder, never run from the work tree, so checking out
# a branch never changes what runs (scripts/hooks.sh). Each hands over to Keel's vendored hook where
# Keel has one.
setup: ## Copy the repository's git hooks into this clone (once per clone, and when they change)
	scripts/hooks.sh install

# Keel's runner over scripts/conventions.rules; it also refuses a vendored file whose hash differs
# from scripts/keel/SHA256SUMS.
conventions: ## Check rule files, caps, emoji, plan identifiers, domain words, links, boundaries and the vendored tooling
	$(KEEL)/repo/conventions.sh

# Unicord's rules and its own checks are tested against throwaway git repositories: each check gets
# a planted violation and must refuse it.
test-scripts: ## Test the convention rules, Unicord's own checks, the hooks and the private check
	scripts/conventions-test.sh

# This repository is public, so nothing private may be committed (AGENTS.md §9).
private-check: ## Check for private addresses and paths and broken links, in every commit not yet on main too
	scripts/check-private.sh
	@if git rev-parse --quiet --verify 'origin/main^{commit}' >/dev/null; then \
	  echo scripts/check-private.sh --history origin/main $(HISTORY_HEAD); \
	  scripts/check-private.sh --history origin/main $(HISTORY_HEAD); fi

size: ## Report each module's size against scripts/budgets.tsv (DIFF=<ref> adds the growth)
	@$(KEEL)/repo/size.sh scripts/budgets.tsv $(DIFF)

check: $(REPOSITORY_CHECKS) sample-check fmt-check lint test ## Run every check that Linux CI runs, cheapest first
	@scripts/hooks.sh check

fmt: ## Format the Swift sources in place
	swift format format --in-place --recursive $(SWIFT_DIRS)

fmt-check: ## Check the Swift formatting and the swift-format rules without changing files
	swift format lint --strict --recursive $(SWIFT_DIRS)

# Warnings are errors everywhere (AGENTS.md §5).
lint: ## Build every target with warnings as errors
	swift build --build-tests -Xswiftc -warnings-as-errors

# --force-resolved-versions turns a stale Package.resolved into an error instead of a silent rewrite.
# Parallel agents share one Mac (AGENTS.md §11), so each test run caps its workers.
TEST_WORKERS ?= 4
test: $(SCRIPT_TESTS) ## Run the tests (TEST_WORKERS=<n> sets the parallel workers)
	swift test --parallel --num-workers $(TEST_WORKERS) --force-resolved-versions

build: ## Build the package
	swift build --force-resolved-versions

# The macOS app and the owner-only targets (AGENTS.md §10). Each refuses to run anywhere but macOS.
MACOS_ONLY = if [ "$$(uname -s)" != Darwin ]; then echo "make $@ runs only on macOS" >&2; exit 1; fi
NOT_DEFINED = echo "make $@: this repository defines no $@ step" >&2; exit 1
PROJECT = apps/macos/Unicord.xcodeproj
# Build output stays inside the checkout (.gitignore), and the build number is the commit count
# (AGENTS.md §5). CI builds unsigned: the signing identity never leaves the owner's Mac.
XCODEBUILD = xcodebuild -quiet -project $(PROJECT) -scheme Unicord \
	-derivedDataPath "$(CURDIR)/build/DerivedData" CURRENT_PROJECT_VERSION="$$(git rev-list --count HEAD)"

# The app bundle holds the CLI and the built-in templates beside the app (scripts/bundle-app.sh).
# APP_CONFIG picks the build: Debug for `make app`, Release for the owner's signed build.
APP_CONFIG ?= Debug
APP_BUNDLE = apps/macos/build/Unicord.app
UI_PACKAGE = apps/macos/UnicordUI
# The app package's build output stays in the checkout's build folder, outside the sources that
# `make fmt-check` walks.
UI_SWIFT = --package-path $(UI_PACKAGE) --scratch-path "$(CURDIR)/build/UnicordUI" --force-resolved-versions

app: ## Build the app, unsigned, into apps/macos/build, with the CLI and templates inside (macOS only)
	@$(MACOS_ONLY)
	$(XCODEBUILD) -configuration $(APP_CONFIG) -destination generic/platform=macOS CODE_SIGNING_ALLOWED=NO \
		CONFIGURATION_BUILD_DIR="$(CURDIR)/apps/macos/build" build
	scripts/bundle-app.sh $(APP_BUNDLE) $(if $(filter Release,$(APP_CONFIG)),release,debug)

app-signed: ## Build the app in Release and sign it with UC_SIGN_IDENTITY; the owner's build (macOS only)
	@$(MACOS_ONLY)
	@[ -n "$$UC_SIGN_IDENTITY" ] || { echo "make app-signed: set UC_SIGN_IDENTITY to the signing identity's name" >&2; exit 1; }
	$(MAKE) app APP_CONFIG=Release
	scripts/sign-app.sh $(APP_BUNDLE)
	@echo "built $(APP_BUNDLE)"

app-test: ## Run the app package's tests with nothing on screen (macOS only)
	@$(MACOS_ONLY)
	swift test $(UI_SWIFT)

test-macos: ## Run the opt-in macOS integration tests (macOS only)
	@$(MACOS_ONLY); UC_MACOS_TESTS=1 swift test --force-resolved-versions --filter MacOS

# The surfaces drawn offscreen from in-memory libraries, in light and dark, into
# build/snapshots for review. It makes images rather than checking behavior, so `make check` and CI
# never run it.
snapshots: ## Draw every surface offscreen in light and dark into build/snapshots (macOS only)
	@$(MACOS_ONLY)
	rm -rf build/snapshots
	UC_SNAPSHOTS="$(CURDIR)/build/snapshots" swift test $(UI_SWIFT) --filter Snapshots
	@ls build/snapshots

release: ## Build, sign, notarize and package a release; the owner only (macOS only)
	@$(MACOS_ONLY); $(NOT_DEFINED)

eval: ## Run the agent eval against real hosts; the owner only
	@$(NOT_DEFINED)

perf: ## Run the performance budgets on the stress corpus (macOS only)
	@$(MACOS_ONLY); $(NOT_DEFINED)

# The generated sample folders (PLAN.md §3.12), written by scripts/sample-data.sh from their seeds.
# The stress corpus is never stored: `make sample` writes it to build/sample/stress and fails unless
# it has the seed's hash. The heavy corpus is stored, and `make sample` rewrites it from the script;
# `sample-check` fails when the stored one differs, and checks the generator's hash on a corpus small
# enough for every `make check`.
HEAVY_CORPUS = spec/format/fixtures/files/samples/heavy

sample: ## Write the stress corpus to build/sample/stress and rewrite the stored heavy corpus
	rm -rf build/sample/stress $(HEAVY_CORPUS)
	scripts/sample-data.sh heavy $(HEAVY_CORPUS)
	scripts/sample-data.sh stress build/sample/stress

sample-check: ## Check the stored heavy corpus and the sample generator's output
	scripts/sample-data.sh check
