# 0009 — Distribute with Developer ID, for Apple silicon on macOS 26 and later

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Agents and editors must reach the data folder without permission prompts, the bundled CLI must run when a host starts it, and the widget extension must read what the app writes for it. How Unicord is signed and shipped decides which of these hold.

The alternatives were:

- **The Mac App Store.** Sandboxing would put the data folder behind security-scoped access for the CLI too, and agents would meet prompts or fail; it also brings review cycles to every release.
- **Developer ID outside the store**, notarized, with the app and the CLI unsandboxed and only the widget extension sandboxed.

The owner's distribution decision of 2026-12-16 chose Developer ID for v1 and asked that a sandboxed store build stay possible later. The owner's platform decisions set macOS 26 and later (2026-12-16) and Apple silicon only (2026-12-17). The updater that same distribution decision named was replaced on 2026-12-17 (record 0018).

## Decision

- **Developer ID**, hardened runtime, notarized and stapled. `make release` builds, signs, notarizes and packages a release, and only the owner runs it, on the owner's Mac. CI builds unsigned and never holds the signing identity.
- **Sandboxing.** The app and the CLI are not sandboxed, so agents and editors reach the data folder without prompts. The widget extension is sandboxed and reads widget snapshots from the App Group only.
- **The CLI** is signed as part of the bundle at `Contents/Helpers/unicord`, without the App Group entitlement (record 0003).
- **Platform.** macOS 26 and later. Every build is `arm64` only: no universal binary and no Intel support.
- **A sandboxed build stays possible.** The data-folder pointer, `data-folder.json`, keeps a bookmark: a plain one, becoming security-scoped once a sandboxed build exists. Choices that would block a sandboxed store build are avoided.
- **Identifiers** are fixed by their own record before the first signed build; a controls extension that needs its own identifier is the `controls` spike's question.
- **Releases** are signed `v<version>` tags with a GitHub Release on the public mirror (records 0017 and 0018).
- **Gate.** Signing, entitlements, identifiers, sandboxing, notarization, the updater and its release keys, and the login item are under the Distribution gate.

## Consequences

- **Buys:** no prompts for agents, editors or the CLI; releases ship on the owner's schedule, without store review; one architecture to build, test and measure.
- **Costs:** the owner holds the signing identity and runs every release by hand; notarization adds minutes per release; Intel Macs and macOS 15 and earlier cannot run Unicord, though Keel's packages support macOS 15 for their other consumers.
- **Unverified here:** the release pipeline end to end. The `release-pipeline` spike signs the app, the helper CLI without the App Group and the extensions, notarizes and staples, serves a signed tag and its zip from a disposable repository, and checks that a bundle swap keeps the login item, the widgets and the App Group's widget snapshots.
- **Forecloses:** a Mac App Store build in v1, and any Intel or universal build.
- **Plan and spec changes:** none.
