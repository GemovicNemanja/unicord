# 0001 — Build the core as one Swift package shared by every executable

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Unicord has three executables (the app, the bundled CLI that also serves MCP, and the widget extension) plus App Intents and, later, an iPhone companion. All of them read the same files, compute the same numbers and, except the widget, write through the same rules. If any two computed a total differently, the person would see two answers to one question.

The live alternatives were:

- **A Rust core with a Swift shell.** It would share code with an earlier app, but needs a generated binding layer, two toolchains and two sets of conventions, for an app whose platform code is all Swift.
- **Swift packages for the shared core**, with the app in Xcode on top.
- **Code per process**, which duplicates parsing and computation and makes parity a matter of discipline.

The owner's architecture decision of 2026-12-16 chose Swift packages and no Rust core. The owner's code-sharing decisions of 2026-12-17 kept that choice and moved every generic utility into Keel, the shared repository (record 0020).

Linux CI minutes cost a tenth of macOS minutes, so code that can be proven on Linux should be.

## Decision

- **One package.** `Package.swift` at the repository root, Swift 6 language mode with strict concurrency, for macOS 26. Its modules are those of `PLAN.md` §2.2: `UnicordFormat`, `UnicordEngine`, `UnicordStore`, `UnicordService`, `UnicordMCP`, the `unicord` executable and the `unicord-eval` development tool, which never ships. The app, its `UnicordUI` package and the widget extension under `apps/macos` import the package's libraries.
- **Two pure modules.** `UnicordFormat` and `UnicordEngine` take bytes, values, an injected clock and an injected time zone. They use no file system, wall clock, current time zone, current locale or network, and import only Keel's pure products. They build and test on Linux, which enforces their purity, and `make conventions` refuses their impure calls.
- **Apple-only targets behind `#if canImport(Darwin)`**, so the package resolves and builds on Linux with the pure modules alone.
- **No binding layer** and no second language in the core.
- **Boundaries.** Each module imports only what its row in `PLAN.md` §2.2 allows; `make conventions` enforces the module imports. A new module needs a decision record.
- **Generic code lives in Keel.** A utility that is not about Unicord comes from a Keel product, never written here (record 0020).

## Consequences

- **Buys:** one language and one build for every surface; parity by construction, because the app, the CLI and MCP call the same `UnicordService` operations; purity proven by the Linux build instead of by review; an iPhone companion can reuse the pure modules unchanged.
- **Costs:** only the two pure modules run in Linux CI. `UnicordStore`, `UnicordService`, `UnicordMCP` and the executables test only on a Mac (the local `make check` and the tag-triggered macOS job); `docs/agent-guide.md` lists those targets. Swift's toolchain sets a floor every contributor and CI image must meet.
- **Forecloses:** sharing a Rust core with another app. What Unicord shares goes through Keel's Swift packages and contracts.
- **Plan and spec changes:** none. `PLAN.md` §2.1 and §2.2 already describe this shape; the size budget per module is in `scripts/budgets.tsv`.
